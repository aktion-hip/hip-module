# Proposal

## Why

The site has no way to present an image archive: editors currently have only text-oriented page templates (`hip-page`, `hip-home-page`). A dedicated page that lists the images of a DAM folder with their caption and date, newest first, gives editors a page they configure with two settings (DAM folder, images per page) and maintain entirely through the DAM.

## What Changes

- Add page template `hip-images-page` with a dialog that extends the `hip-page` field set with an "Images" tab:
  - a pointer to a DAM folder,
  - the number of images per page (default 10).
- Render the page with the same shell as `hip-page` (wrapper, header, footer, theme CSS), without editable content areas.
- List direct child image assets (`mimeType` `image/*`) of the configured DAM folder, sorted by date DESC; display date as `YYYY-MM-DD` from `dc:date`, falling back to `jcr:created`.
- Render each image as a row: caption (asset property `caption`) and date on the left, original-size image on the right; rows stack responsively.
- Server-side pagination via `?page=N` (1-based; invalid -> 1, overflow -> last page) with a pagination bar using the theme's existing `ul.pagination` styles.
- Register the page in `sites/hip.yaml` template availability, add de/en i18n labels for dialog fields and pagination, and add page-specific CSS to `hip.css`.

## Capabilities

### New Capabilities

- `images-page`: behavior of the `hip-images-page` content page — configuration (DAM folder pointer, images per page), selection/sorting of DAM assets, row layout (caption, date, image), server-side pagination, and graceful handling of empty or invalid configuration.

### Modified Capabilities

- None.

## Impact

- New files: `templates/pages/hip-images-page.{yaml,ftl}`, `dialogs/pages/hip-images-page.yaml` (all three exist as scaffolds and are revised).
- Modified files: `sites/hip.yaml`, `i18n/hip-module-messages_{en,de}.properties`, `webresources/css/hip.css`.
- Reads the `dam` workspace: child `mgnl:asset` nodes and their `caption`, `dc:date`, and `jcr:created` properties.
- No breaking changes; no new runtime dependencies.
