# Erik Haufs — personal website

This is the source for [www.haufs.de](https://www.haufs.de), an academic website built with Jekyll and based on Academic Pages / Minimal Mistakes. The site has English, German, and French versions.

Most updates belong in **one shared data file or collection record**. The three language pages reuse those records. Dates, links, names, paper statuses, and formatting no longer need separate edits in each language.

## Where to make a change

| Change | Edit |
| --- | --- |
| News | `_data/news.yml` |
| CV education, employment, awards, service, or skills | `_data/cv.yml` |
| Email, office, postal address, and affiliation | `_data/contact.yml` |
| Homepage introduction | `_pages/about.md`, `_pages/de/about.md`, `_pages/fr/about.md` |
| Research interests | `_data/research.yml` |
| Publications, including their status | One file in `_publications/` |
| Talks, conference contributions, and research visits | One file in `_talks/` |
| Teaching | One file in `_teaching/` |
| Navigation order | `_data/navigation.yml` |
| Shared labels and homepage wording | `_data/i18n.yml` |
| Research labels, talk types, and map wording | `_data/research-ui.yml` |
| Publication category headings | `_data/publication_categories.yml` |
| Language names and locales | `_data/languages.yml` |
| Site name, domain, and social profiles | `_config.yml` |
| Photos and downloadable documents | `images/` and `files/` |
| Colors, typography, layout, and print styles | `_sass/_site.scss` |
| Mobile navigation and print-button behavior | `assets/js/site.js` |

Keep YAML indentation consistent: use spaces, never tabs. Quote values containing a colon and quote years or dates intended as display text. Text fields with `en`, `de`, and `fr` need all three translations; proper names, dates, and links normally sit outside those fields.

Do not edit `_site/`: Jekyll recreates it at each build. The templates in `_layouts/` and `_includes/` control shared presentation.

## Add news

Add an entry to `_data/news.yml`, with a unique short `id`, a shared `period` (`YYYY` or `YYYY-MM`), and translated text. For example:

```yaml
- id: new-research-update
  period: "2026-09"
  text:
    en: "Describe the research update here."
    de: "Die Neuigkeit hier beschreiben."
    fr: "Décrire ici cette actualité de recherche."
  url: /publications/
```

The link is optional. Keep entries in newest-first order. The homepage shows recent news and gives access to older entries. Write the three versions together so readers see the same update in every language.

## Update the CV

`_data/cv.yml` contains the CV sections and their entries. A typical entry looks like this:

```yaml
- period: "2024–2027"
  title:
    en: Research associate
    de: Wissenschaftlicher Mitarbeiter
    fr: Chercheur scientifique
  institution: rub
  facts:
    project: ClimXtreme
  details:
    - en: "Research in the %project% project."
      de: "Forschung im Projekt %project%."
      fr: "Recherche dans le projet %project%."
```

Place an entry inside the appropriate section's `entries` list. `institution` refers to an entry under `institutions` in the same file. Shared values in `facts` are substituted into translated `details` using `%fact_name%`; changing a fact once updates all three versions. Dates belong in `period`. Use `expected: true` when the end date is anticipated. Entries in the skills section may omit a period.

Research visits in the employment section use `visit: RECORD_ID` to reference the `record_id` of a `_talks` file. Edit that record’s `year`, `cv_entry` (translated titles/details and shared host/duration facts), venue, and location once for the CV, talk page, and map.

The publications, talks, and teaching sections read their collections automatically. Update those collection files instead of duplicating their information in the CV. Keep section `id` values stable because the CV navigation links to them.

To make a PDF, open the CV in the desired language and select **Print / save as PDF** (or use your browser's Print command). Choose “Save as PDF” in the print dialog. The print layout hides navigation and controls and includes the CV content. Disable the browser's extra headers and footers for a cleaner document. Review the preview before saving; pagination varies with browser, paper size, and scale.

## Add or update a publication

Copy a record in `_publications/` to a new `.md` file. The YAML block between the opening `---` lines is the record's metadata. Give the new record a unique, permanent `permalink`.

```yaml
---
title: "Title of the paper"
permalink: /publication/new-paper/
layout: publication
collection: publications
lang: en
description: "A short description of the paper."
authors: "Author, A., and Haufs, E."
year: "2026"
sort_order: "2026-09"
category: preprints
status: submitted
venue: "Journal name"
featured: true
arxiv_url: "https://arxiv.org/abs/REPLACE_WITH_ID"
arxiv_id: "REPLACE_WITH_ID"
pdf_url: "https://arxiv.org/pdf/REPLACE_WITH_ID"
abstract: "The paper’s abstract."
---
```

Replace example values and remove links or fields that do not apply. The categories currently available are `articles`, `preprints`, `working`, and `theses`. Status values are `published_online`, `accepted`, `submitted`, `working`, and `thesis`; an optional `doi` (without `https://doi.org/`) adds a DOI link. A submitted paper can use `category: preprints` and `status: submitted`; when accepted, update its category, status, venue, and year in this record.

`sort_order` determines display order; use a quoted `YYYY-MM` or `YYYY-MM-DD` value. `featured: true` makes a paper eligible for the homepage's selected publications. Keep the selection small. The publication list and CV use the same record.

Paper titles and abstracts stay in their original English across all three languages. Category headings, status labels, and controls are translated. The list offers expandable abstracts; each paper also has a detail page. Store an uploaded PDF in `files/` and use a link such as `/files/paper.pdf`.

## Add talks and teaching

Copy an existing record in the appropriate collection, assign a unique `permalink`, and update the title, year, venue, and description.

For a talk, use `type_key: talk`, `contributed`, `invited`, `poster`, `workshop`, `visit`, or `contribution`. Set `date_precision: day` and `date: "YYYY-MM-DD"` when the day is known. If only a year is known, use `date_precision: year`, set `year`, and omit `date`. Keep `sort_order` consistent with the known date. Do not invent a precise date to make an entry sort correctly. Research titles can remain in English.

Teaching records use `titles` and `descriptions` dictionaries with `en`, `de`, and `fr`, plus shared `period`, `sort_order`, venue, and location values. The translated teaching list and all CV versions reuse these records.

### Update the optional talks map

The talks list is the complete record. A talk appears on the map when it has a `map_city` that matches a location in `_data/talkmap_locations.yml`. Add a location there when needed, using a known latitude and longitude and following the existing entries.

After changing talks or map locations, run:

```bash
ruby scripts/generate-talkmap.rb
```

Commit the resulting `talkmap/locations.json` together with its source edits. The generator uses local data; it does not need a geocoding service. CI checks that the generated file is up to date:

```bash
ruby scripts/generate-talkmap.rb --check
```

## How the languages and URLs work

The default English pages live at `/`, `/cv/`, `/publications/`, and similar URLs. German and French pages use `/de/` and `/fr/` prefixes. Most `_pages/` files are short wrappers with a shared `layout`, a `lang`, a `translation_key`, and their own title, description, and permalink.

Equivalent pages must have the same `translation_key` and one wrapper per language. The header uses that key to keep visitors on the equivalent page when they switch languages. The key also connects the pages' search-engine language links. Navigation entries refer to keys such as `about`, `publications`, `talks`, `teaching`, `cv`, and `contact`, rather than hand-built URLs.

When adding a new translated section, create all three wrappers, add labels to the dictionaries, and add its key to `_data/navigation.yml` if it should appear in the header. Collection detail pages use their original content language; their translated indexes remain available through navigation. Keep existing permalinks stable. If a URL must change, use `redirect_from` to retain a route from its old address, provided that route does not belong to another page.

## Preview locally

Install Ruby with its development headers and Bundler first. The CI workflow uses Ruby 3.3 and Bundler 2.5.23; use those versions for a matching local environment. A compiler and `make` are needed for native gems. No npm build is needed. Then, from this repository:

```bash
bundle install
bundle exec jekyll serve --livereload --host 127.0.0.1
```

Open <http://127.0.0.1:4000>. Jekyll rebuilds most content changes automatically. Restart the server after changing `_config.yml`. Stop it with `Ctrl+C`. Use `bundle exec` so commands use the versions selected by this project's Gemfile.

If Bundler cannot write to the system gem directory, install gems inside the project instead:

```bash
bundle config set --local path vendor/bundle
bundle install
```

The local Bundler configuration and generated gem files are ignored by Git. Do not delete a dependency lockfile as a routine troubleshooting step; it records dependency versions.

## Check changes before publishing

From the repository root, run:

```bash
ruby scripts/check-site.rb
ruby scripts/generate-talkmap.rb --check
bundle exec ruby tests/check_site_test.rb
JEKYLL_ENV=production bundle exec jekyll build --trace
bundle exec ruby scripts/check-site.rb --site _site
```

The first command needs only Ruby. It checks duplicate URLs, equivalent language pages, missing translations, navigation targets, record metadata, and accidentally enabled template examples. The final command checks generated internal links, fragments, assets, page languages, canonical URLs, and language equivalents. External websites are not fetched, so check new external links yourself.

The GitHub Actions workflow in `.github/workflows/check-site.yml` runs these checks on pushes and pull requests. It validates the website; it does not deploy it. Publishing remains controlled by the repository's GitHub Pages settings. Preview both narrow and wide layouts and check the print preview when changing styles.

Template blog posts, portfolio items, and demonstration pages are retained with `published: false`. Leave them disabled unless you deliberately replace them with real content and complete their routing and translation metadata.

## Theme credits

The site builds on [Academic Pages](https://github.com/academicpages/academicpages.github.io) and [Minimal Mistakes](https://github.com/mmistakes/minimal-mistakes). Their licenses and original attribution are retained in this repository.
