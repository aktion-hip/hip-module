# Design

## Context

See `proposal.md` for motivation and `specs/images-page/spec.md` for requirements.

- Target: Magnolia 6.3.3 light module `hip-module`, FreeMarker-only (no Java code in the module).
- Existing pages (`hip-page`, `hip-home-page`, `hip-proxy`) establish the conventions this page follows:
  - theme CSS loaded through `sitefn` in `<head>`, JS through `resfn`;
  - `templates/includes/header.ftl` and `footer-home.ftl` includes;
  - page-specific CSS appended to `webresources/css/hip.css`;
  - page templates registered in `sites/hip.yaml` (`templates.availability.templates`);
  - dialog/template labels in `i18n/hip-module-messages_{de,en}.properties`.
- The theme (`webresources/css/main.css`, HTML5UP Dimension) already provides a `.row` / `.col-*` grid that collapses columns to full width at `max-width: 736px`, and `ul.pagination` styles (first/last item = prev/next, `.page.active` for the current page, middle items hidden on very small screens).
- Scaffolds exist for `templates/pages/hip-images-page.{yaml,ftl}` and `dialogs/pages/hip-images-page.yaml` and are revised rather than created from scratch.

## Goals / Non-Goals

**Goals:**
- One page template, one dialog, one template script, small CSS additions; no Java code.
- Deterministic, cache-friendly URLs per page (`?page=N`) with no JavaScript required.
- Reuse the `hip-page` shell and theme grid/pagination markup so the page looks native.

**Non-Goals:**
- No image renditions or server-side resizing (original-size display is a requirement).
- No lightbox, slideshow, or click-to-enlarge behaviour.
- No recursive folder traversal, no asset management from the page.
- No editable content areas on this page.
- No changes to Magnolia cache configuration unless the cache risk below materialises.

## Decisions

### 1. Read assets from the DAM workspace as JCR nodes
The `damLinkField` dialog property stores a `jcr:<uuid>` reference, verified on the author instance (`damFolder = jcr:0bab4dac-8f78-4c5f-9754-955ddf9caf1e` for `/hip/series/obstacles`). Strip the `jcr:` prefix and resolve the UUID in the `dam` workspace with `cmsfn.contentById(uuid, "dam")` (verified on the author instance; passing the prefixed value returns nothing). Take its immediate children of type `mgnl:asset` with `cmsfn.children(folder, "mgnl:asset")`. Read `caption` (`asset.caption`), `dc:date` and `jcr:created` (`asset["dc:date"]`, `asset["jcr:created"]`; the latter is a date value) as JCR properties of the asset node; `asset.@uuid` exposes the identifier. The MIME type lives on the asset's `jcr:content` node: `asset["jcr:content"]["jcr:mimeType"]` (verified: `image/jpeg`, `image/png`).
Rationale: the caption is a plain JCR property `caption` on the asset node, not a mapped DAM metadata field, and the date properties are JCR properties too. Using the DAM Asset API/metadata mapping would add indirection and would not expose `caption` without a mapping.
Failure handling: a missing, unresolvable, or non-folder pointer yields an empty list; missing or empty `caption` yields a blank caption.
Filtering: keep assets whose MIME type starts with `image/`; direct children only.

### 2. Normalize into a sortable list in FreeMarker
Map each asset to a hash with display values (caption, formatted date, original image URL, filename) plus one composite sort key: an inverted timestamp (fixed-width, zero-padded) concatenated with the filename. Sorting by that key gives date DESC, filename ASC in a single `?sort_by` pass, which keeps order stable across pages.
Date resolution: use `dc:date` when present and parseable, otherwise `jcr:created`; if neither exists, use timestamp 0 so the entry sorts last. `asset["jcr:created"]` is exposed as a date/time value and formats with `?string("yyyy-MM-dd")` (verified on the author instance; the test assets have no `dc:date`, so the fallback branch is exercised). Normalizing to one comparable key avoids FreeMarker `?sort_by` errors on missing or mixed-type properties.
Alternatives: Java code-behind for sorting — unnecessary, the module has no Java; relying on JCR child order — not guaranteed and not date-sorted.

### 3. Server-side pagination via `?page=N`
Read the `page` query parameter from the request in the template with `ctx.request.getParameter("page")` (verified on the author instance; `ctx.parameters.page` and `ctx.getParameter("page")` also return it), parse to an integer (default 1), and clamp to `[1, pageCount]` where `pageCount = max(1, ceil(total / perPage))`. Page size is the configured value when it is a positive integer, otherwise 10. Slice the sorted list with FreeMarker `?chunk(perPage)` (index `page - 1`).
Render `ul.pagination` only when `pageCount > 1`: one item per page linking to `${cmsfn.link(content)}?page=N`, current page as `.page.active`, first/last items act as previous/next so the theme's small-screen behaviour still gives a usable control. Link text and any labels come from the i18n bundles (de/en).
Alternatives considered: client-side JS show/hide — rejected; heavier HTML for large folders, no no-JS support, no deep links, and the user chose server-side. Java templating function — not needed.

### 4. Reuse the `hip-page` shell and theme grid
The template script mirrors `hip-page.ftl`: theme CSS via `sitefn`, the same `<title>` composition, header/footer includes, breadcrumb (driven by `showBreadcrumb`), `<h1>` title, teaser, and `resfn` JS include. No `@cms.area` calls and no `areas` in the template YAML.
The `<body>` carries both classes: `hip-page hip-images-page ${cmsfn.language()}` so the existing `.hip-page` rules (background, `#main .inner` width, header, breadcrumb, footer colours) apply unchanged and only gallery-specific rules live under `.hip-images-page` in `hip.css`.
Each image row uses the theme grid: `.row` with `.col-4 col-12-small` for caption and date on the left and `.col-8 col-12-small` for the image on the right. The `-small` variants set both columns to full width at `max-width: 736px`, producing the stacked narrow-screen layout with text first (the base `.col-4`/`.col-8` widths do not collapse by themselves). The caption/date text block is aligned to the top of the row and right-aligned within its column (`align-items: flex-start` on the row, `text-align: right` on the meta column), so it sits flush against the image side.
Image element: original asset URL, `loading="lazy"`, and CSS `max-width: 100%; height: auto; display: block` so the original scales down to its column but is never upscaled.
Caption is rendered through FreeMarker's HTML auto-escaping (no explicit `?html`, which would double-escape); the same escaped value is used for `alt` (empty for `alt` when there is no caption). Verified: `<` and `&` in a caption display literally and are not interpreted as markup.

### 5. Dialog and i18n
The dialog mirrors the `hip-page` fields and tabs (title, navigationTitle, windowTitle, hideInNav, showBreadcrumb, keywords, description, teaser) and adds an "Images" tab with:
- `damFolder` — DAM folder pointer field (`$type: damLinkField`, verified in the author instance: it opens the DAM chooser without a custom `datasource`, allows choosing a folder, and stores `jcr:<uuid>`);
- `imagesPerPage` — plain `textField` (Magnolia 6.3 has no dedicated integer field); the template parses it as a positive integer and falls back to 10 when missing, zero, negative, or non-numeric, so the value is stored as a string.

New labels use message keys under `hip.page.images.*` in both `i18n/hip-module-messages_en.properties` and `hip-module-messages_de.properties`. The site is bilingual (`de` fallback) so both bundles are required.

### 6. Site registration
Add the template to `sites/hip.yaml` under `templates.availability.templates` so editors can select it in the Pages app.

### 7. Original image URL through DAM helpers
Build the image URL from the asset via Magnolia's DAM FreeMarker helpers rather than hand-assembling `/.imaging/...` URLs, so author/public context paths are handled correctly. Verified on the author instance: `damfn.getAssetLink("jcr:" + asset.@uuid)` returns the direct original asset link (`/magnoliaAuthor/dam/jcr:<uuid>/<name>.<hash>.<ext>`); the two-argument `damfn.getAssetLink(itemKey, "original")` returns an `/.imaging/...` rendition URL and is not used.

## Risks / Trade-offs

- **Page cache vs. query string** (resolved on the author instance): in the 6.3.3 default page cache the `parameters` deny voter (`RequestHasParametersVoter`, level 4, whitelist only `^utm_.*$`) bypasses caching for any request carrying query parameters, and `onAuthor` bypasses all author requests. Requests with `?page=1` and `?page=2` rendered distinct pages; no cache configuration change is required. Revisit only if the parameter whitelist is widened later.
- **Original-size images are heavy**: multi-MB downloads per page. → `loading="lazy"` plus column-constrained CSS; accepted trade-off since renditions were explicitly ruled out.
- **`dc:date` availability**: the test assets have no `dc:date` property and the `dc:` namespace prefix is not registered in this instance's dam repository, so only the `jcr:created` fallback could be exercised live; the same bracketed property access works for both names. → Keep the `dc:date` check conditional and fall back to `jcr:created`.
- **Timezone in displayed dates**: formatting uses the server's timezone; a timestamp near midnight could display on an adjacent day. → Sort and display from the same resolved timestamp; date-only `dc:date` values are unaffected.
- **Folder pointer storage format**: verified in the author instance — `damLinkField` stores `jcr:<uuid>` (identifier), not a path. → Resolve by identifier in the `dam` workspace; invalid or non-folder values degrade to an empty list.
- **Unpublished DAM content**: on the public instance only published folders/assets are visible; expected Magnolia behaviour, no action.
- **Page shifting across time**: adding newer images moves items to later pages. Inherent to date-sorted pagination; accepted.

## Migration Plan

- Deploy via the existing light-module copy workflow (git push to `production` branch, GitHub Action copies files). No JCR/DB migration.
- Editors then create a page with `hip-images-page` and configure DAM folder and page size.
- Rollback: revert the commit. Before/with rollback, editors should convert or delete any pages using the template, and the template entry should be removed from `sites/hip.yaml`.
