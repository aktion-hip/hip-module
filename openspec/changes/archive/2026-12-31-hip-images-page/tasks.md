# Tasks

## 1. Verify Magnolia 6.3.3 specifics

- [x] 1.1 Confirm which dialog field type selects a DAM folder and what value it stores (candidate `damLinkField`; fallbacks `linkField` for the DAM app, then a text field holding the DAM path). Verify by saving a value with the chosen field in the author instance and inspecting the stored page property.
- [x] 1.2 Confirm the FreeMarker accessor for request query parameters (read `?page=2` in a scratch template), the DAM helper for an asset's original link, and bracketed access to the `dc:date` and `jcr:created` JCR properties. Verify by rendering a scratch template on the author instance that prints the parsed parameter, an asset's original URL, and its dates.
- [x] 1.3 Confirm whether the 6.3.3 page cache key includes the query string when rendering a cached page with different `?page=N` values. Verify by requesting two different `?page` values and observing whether distinct pages are rendered; record the result and whether cache configuration must change.

## 2. Dialog, i18n, site registration

- [x] 2.1 Revise `dialogs/pages/hip-images-page.yaml`: mirror the `hip-page` fields and tabs, and add an "Images" tab with `damFolder` (using the field from 1.1) and `imagesPerPage` (integer, default 10). Verify the dialog opens in the author instance, shows all fields, and saves values that appear on the page node.
- [x] 2.2 Add `hip.page.images.*` message keys for the new dialog labels and pagination text to both `i18n/hip-module-messages_en.properties` and `i18n/hip-module-messages_de.properties`. Verify the dialog and page labels render in English and German.
- [x] 2.3 Register the template in `sites/hip.yaml` under `templates.availability.templates`. Verify `hip-images-page` is selectable when adding a page in the Pages app.
- [x] 2.4 Revise `templates/pages/hip-images-page.yaml`: remove the boilerplate `areas` and keep `title`, `templateScript`, `renderType`, `dialog`, `visible`. Verify the template loads and the rendered page exposes no editable areas.
- [x] 2.5 Add the new page to the feature list in `README.md`. Verify the README lists the page alongside the existing pages.

## 3. Page shell and image gallery

- [x] 3.1 Rework `templates/pages/hip-images-page.ftl` shell to mirror `hip-page.ftl`: theme CSS via `sitefn`, title, header include, breadcrumb conditioned on `showBreadcrumb`, heading and teaser, footer include, `resfn` JS, and body classes `hip-page hip-images-page ${cmsfn.language()}`. Verify a test page renders the same header, footer, breadcrumb, and teaser as a `hip-page`.
- [x] 3.2 Implement DAM folder resolution and asset selection: resolve the configured folder in the `dam` workspace, take only direct child `mgnl:asset` children whose `mimeType` starts with `image/`, resolve the original image URL, and treat a missing/unresolvable/empty folder or unset pointer as an empty list. Verify with a test folder containing images, a subfolder with images, a non-image asset, and an empty/missing folder case: only direct child images are listed and no errors occur in the other cases.
- [x] 3.3 Implement entry normalization and sorting: caption from the `caption` property (plain text, HTML-escaped, blank when absent), date from `dc:date` else `jcr:created` formatted `YYYY-MM-DD`, and deterministic ordering date DESC with filename ASC tie-break. Verify with test assets having distinct dates, equal dates, `dc:date` present/absent, missing captions, and captions containing `<` or `&`.
- [x] 3.4 Render each sorted entry as a row: left `.col-4` column with caption and date, right `.col-8` column with the original image (`loading="lazy"`, `alt` = caption or empty). Verify the rendered HTML has caption/date left and image right, original URL as `src`, and correct `alt`.
- [x] 3.5 Add `.hip-images-page` rules to `webresources/css/hip.css` for row spacing and image sizing (`max-width: 100%`, `height: auto`, `display: block`). Verify on a wide viewport the image sits right of the text without distortion, and at `max-width: 736px` the caption/date and image stack.

## 4. Server-side pagination

- [x] 4.1 Implement the `page` query parameter handling: parse to an integer, default 1, clamp to `[1, pageCount]`; page size from `imagesPerPage` when positive else 10; slice the sorted list per page. Verify with more images than the page size that no parameter shows the first `perPage` images, `?page=2` shows the next set, invalid/zero/negative values show page 1, and a value beyond the last page shows the last page.
- [x] 4.2 Render the `ul.pagination` bar with a link per page, `.page.active` on the current page, prev/next as first/last items, localized labels, and no bar when there is a single page or no images. Verify page links navigate to the right `?page=N`, the active item is marked, and the bar is absent for a single page.

## 5. Integration verification

- [x] 5.1 Walk through all scenarios in `specs/images-page/spec.md` end-to-end on the author instance using a test DAM folder and a configured test page, including the shell comparison with a `hip-page` and the de/en label checks. Verify every scenario passes and record any deviation.
- [x] 5.2 If 1.3 showed the cache ignores the query string, adjust cache configuration to include it (or exclude the page) and verify different `?page=N` URLs render their own page on a cached request; otherwise confirm cached requests for different `?page` values render distinct pages.

## Workflow follow-up

- Archive the change after review and merge are complete.
- Verify the archived spec exists under `openspec/specs/` and the change directory is archived.
