# Proposal

## Why

Images currently reach the DAM only through the Assets app. External producers need a simple, authenticated way to upload an image with a caption and a date into a DAM folder so it can be shown on the public `hip-images-page`. Magnolia light modules cannot carry the Java/JAX-RS endpoint required for a multipart, permission-checked, publishing upload, so the endpoint needs its own Java module.

## What Changes

- Add a new Java Maven module repository `hip-api` (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`, built against Magnolia 6.4.13, Java 17) that provides a REST endpoint `POST /<context>/.rest/upload` accepting `multipart/form-data`:
  - `image` (required file part; content-sniffed raster image, `image/svg+xml` rejected),
  - `caption` (optional; stored in the asset's `caption` property),
  - `date` (optional, `YYYY-MM-DD`; stored in the asset's `mgnl:created` property),
  - `dam-folder` (required, `jcr:<uuid>` of an existing DAM folder).
- Authenticate with HTTP Basic using a technical Magnolia user who has URI access to `/.rest/upload*` and write permission on the DAM folder.
- Validate inputs and size (default 10 MB, configurable), assign a unique asset node name on filename collision, and return `201 Created` with a JSON asset descriptor or a JSON error body with mapped status codes.
- Publish the newly created asset to the public instance via Magnolia's `default:publish` command after creating it; require the target folder to be published already (`409` otherwise) and roll back the created asset if publishing fails (`502`).
- Ship the endpoint definition YAML, module descriptor and Java class inside the `hip-api` JAR and deploy it only to the author instance's `WEB-INF/lib`; `hip-module` stays a pure light module.
- Change `hip-images-page` date resolution: use the asset's `mgnl:created` property when present, otherwise `jcr:created` (remove the `dc:date` lookup and requirement).

## Capabilities

### New Capabilities

- `image-upload-api`: the authenticated REST image upload behavior — request fields and authentication, image/size/date/folder validation, unique asset naming, DAM asset creation, publishing and rollback, and response/error contract.

### Modified Capabilities

- `images-page`: asset date resolution changes from `dc:date` (fallback `jcr:created`) to `mgnl:created` (fallback `jcr:created`).

## Impact

- New repository `hip-api` (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`): Maven Java module for Magnolia 6.4.13 (endpoint class, Magnolia module descriptor, `restEndpoints/upload.yaml`, CI build and deployment of the JAR to `webapps/magnoliaAuthor/WEB-INF/lib`).
- Modified in `hip-module`: `templates/pages/hip-images-page.ftl` (date property lookup) and the `images-page` spec (date resolution requirement). Optionally the README feature list.
- Uses the bundled Magnolia 6.4.13 modules: REST Integration/Services 4.0.11 (Jakarta JAX-RS, RESTEasy 6.2.19 multipart), DAM 6.0.11 (`magnolia-dam-api` / `magnolia-dam-jcr`), Publishing 4.0.7 (`magnolia-publishing-core`) and `magnolia-core` (JCR, `NodeTypes`), on Java 17.
- Operational prerequisites: the technical user needs a role granting URI access to `/.rest/upload*` in addition to DAM folder write permission, and the target DAM folder must already be published to the public instance.
- No breaking change to existing pages; existing assets without `mgnl:created` continue to display their `jcr:created` date.
