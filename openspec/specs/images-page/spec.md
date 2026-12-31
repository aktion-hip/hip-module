# images-page Specification

## Purpose

A configurable content page that lists the images of a DAM folder as dated rows with a caption, newest first, with server-side pagination over the configured page size.

## Requirements

### Requirement: Page template and shell
The site SHALL offer a page template `hip-images-page` that renders with the same site shell as `hip-page` (theme styles, header, footer, page title, teaser, and optional breadcrumb) and SHALL NOT provide editable content areas.

#### Scenario: Editor creates an images page
- **WHEN** an editor creates a page using the `hip-images-page` template and opens it
- **THEN** the page renders with the site's header, footer, theme styles, title, teaser, and optional breadcrumb, and exposes no editable content areas for components

#### Scenario: Breadcrumb follows page setting
- **WHEN** the page's "show breadcrumb" setting is enabled
- **THEN** the breadcrumb is rendered as on a `hip-page`

#### Scenario: Template is selectable in the site
- **WHEN** an editor adds a page under the site
- **THEN** `hip-images-page` is available among the site's page templates

### Requirement: Page configuration
The page dialog SHALL offer the standard `hip-page` fields plus a DAM folder pointer and a number of images per page, and the rendered page SHALL use the configured values.

#### Scenario: Editor configures the gallery
- **WHEN** an editor selects a DAM folder and a positive number of images per page and saves the dialog
- **THEN** the page lists images from that folder with at most that many images per page

#### Scenario: Images per page not set
- **WHEN** the number of images per page is missing, zero, negative, or not a number
- **THEN** 10 images per page are used

#### Scenario: Dialog labels are localized
- **WHEN** the editor is shown the dialog in German or English
- **THEN** the dialog labels are displayed in that language

### Requirement: Image selection from DAM folder
The page SHALL list only the direct child assets of the configured DAM folder whose MIME type is an image type (`image/*`). Subfolders SHALL NOT be traversed and non-image assets SHALL NOT be listed.

#### Scenario: Folder contains images and subfolders
- **WHEN** the configured folder has direct child images and subfolders that also contain images
- **THEN** only the direct child images are listed; images inside subfolders are not

#### Scenario: Non-image assets are excluded
- **WHEN** the configured folder contains a non-image asset such as a PDF or video
- **THEN** that asset is not listed

#### Scenario: Folder is empty or does not exist
- **WHEN** the configured DAM folder does not exist or contains no image assets
- **THEN** no image rows are rendered and the page renders without error

#### Scenario: No folder configured
- **WHEN** no DAM folder is configured for the page
- **THEN** no image rows are rendered and the page renders without error

### Requirement: Ordering
Listed images SHALL be ordered by date descending. Images with the same date SHALL be ordered by filename ascending so that pagination is deterministic.

#### Scenario: Newest first
- **WHEN** the folder contains images with different dates
- **THEN** images appear newest date first, older dates later

#### Scenario: Equal dates
- **WHEN** two or more images share the same date
- **THEN** they appear in ascending filename order

### Requirement: Asset date resolution and display
Each image's date SHALL be the asset's `dc:date` property when present, otherwise its `jcr:created` property, and SHALL be displayed in the format `YYYY-MM-DD`.

#### Scenario: Asset has a metadata date
- **WHEN** an asset has a `dc:date` property
- **THEN** that date is used for sorting and displayed as `YYYY-MM-DD`

#### Scenario: Asset has no metadata date
- **WHEN** an asset has no `dc:date` property
- **THEN** its `jcr:created` date is used for sorting and displayed as `YYYY-MM-DD`

### Requirement: Image row layout
Each listed image SHALL be rendered as a row with the caption and date on the left and the image on the right. On narrow viewports the row SHALL stack so text and image do not overlap.

#### Scenario: Desktop row
- **WHEN** the page is viewed on a wide viewport
- **THEN** each image appears as a row with its caption and date in the left column and the image in the right column

#### Scenario: Narrow viewport
- **WHEN** the page is viewed on a narrow viewport
- **THEN** the caption/date and the image are stacked in a single column

### Requirement: Original-size image display
The displayed image SHALL be the original asset, not a generated rendition, scaled to fit its column while preserving its aspect ratio.

#### Scenario: Image fits its column
- **WHEN** an original image is wider than its column
- **THEN** it is scaled down to the column width without distortion

#### Scenario: Image is small
- **WHEN** an original image is narrower than its column
- **THEN** it is displayed at its original size

### Requirement: Caption and alternative text
The caption SHALL be the asset's `caption` property rendered as plain text. When the property is missing or empty, the caption SHALL be blank. The image's alternative text SHALL be the caption, or empty when there is no caption.

#### Scenario: Asset has a caption
- **WHEN** an asset has a `caption` property (for example `Zürich`)
- **THEN** the caption is displayed in the left column and used as the image's alternative text

#### Scenario: Caption contains HTML characters
- **WHEN** the `caption` property contains characters such as `<` or `&`
- **THEN** they are displayed literally as text and not interpreted as markup

#### Scenario: Asset has no caption
- **WHEN** an asset has no `caption` property or it is empty
- **THEN** the caption line is blank and the image renders with empty alternative text

### Requirement: Server-side pagination
The page SHALL paginate the sorted list on the server using a 1-based `page` query parameter, showing at most the configured number of images per page. A missing or invalid page value SHALL select page 1, and a page beyond the last page SHALL select the last page.

#### Scenario: First page
- **WHEN** the page is requested without a `page` parameter
- **THEN** the first configured number of newest images is displayed

#### Scenario: Requesting a later page
- **WHEN** the page is requested with `?page=2`
- **THEN** the next configured number of images in the sorted list is displayed

#### Scenario: Invalid page value
- **WHEN** the `page` parameter is missing, non-numeric, zero, or negative
- **THEN** page 1 is displayed

#### Scenario: Page beyond the last page
- **WHEN** the `page` parameter is greater than the number of available pages
- **THEN** the last page is displayed

### Requirement: Pagination navigation
When the images span more than one page, the page SHALL display a pagination bar with links to each page and mark the current page. When all images fit on one page, no pagination bar SHALL be displayed.

#### Scenario: Multiple pages
- **WHEN** the sorted list spans more than one page
- **THEN** a pagination bar shows a link for each page, marks the current page as active, and links navigate to the corresponding `?page=N` URL

#### Scenario: Single page
- **WHEN** all images fit on the first page or there are no images
- **THEN** no pagination bar is displayed

#### Scenario: Pagination labels are localized
- **WHEN** the site is viewed in German or English
- **THEN** any text labels on the pagination controls appear in that language
