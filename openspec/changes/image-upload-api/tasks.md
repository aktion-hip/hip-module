# Tasks

Tasks in groups 2–4 are carried out in the new `hip-api` repository (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`); groups 1 and 5–6 touch the author instance and this `hip-module` repository.

## 1. Verify Magnolia 6.4.13 specifics

- [ ] 1.1 Confirm the author and public webapps contain REST Integration/Services 4.0.11 (with RESTEasy 6.2.19 `resteasy-multipart-provider`), DAM 6.0.11 and Publishing 4.0.7, record the author JVM version (expected Java 17), and confirm Maven access to the Magnolia Nexus repository. Also compare the existing `hip-module` workflow target path (currently `magnolia-6.3.3`) with the running 6.4.13 Tomcat bundle. Verify by listing `WEB-INF/lib`, running `java -version` on the author host, resolving the 6.4.13 BOM/dependencies with Maven, and recording the actual deploy paths.
- [ ] 1.2 Confirm whether existing DAM assets have `mgnl:created` (and as a DATE), and compare the current `hip-images-page` dates with those values. Verify by inspecting a sample of assets and rendering a test images page; record whether any existing asset would change its displayed date after the template change.
- [ ] 1.3 Confirm HTTP Basic authentication with a technical user against a stock REST endpoint (e.g. `/.rest/status/v1`) and determine the exact role/ACL setup for URI access to `/.rest/upload*` plus DAM folder write. Verify with `curl -u user:password` returning 200 for the permitted user, 401 for wrong credentials, and 403 for a user without URI permission; record the Security app configuration steps.

## 2. Create the `hip-api` module and build/deploy pipeline

- [ ] 2.1 Create the `hip-api` Maven repository (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`, name `HIP API`, description `HIP REST API`) with a POM importing `info.magnolia.bundle:magnolia-bundle-parent:6.4.13` (Java 17; dependencies for REST integration, RESTEasy multipart provider, DAM API/JCR, publishing core, core, Jakarta/Wildfly APIs, Tika, tests) and module descriptor `META-INF/magnolia/hip-api.xml` declaring the runtime module dependencies. Verify `mvn package` succeeds and the JAR contains the module descriptor and manifest.
- [ ] 2.2 Add `src/main/resources/hip-api/restEndpoints/upload.yaml`, the `UploadEndpointDefinition` (implementation class `UploadEndpoint`, `maxUploadSize` default `10485760`) and a minimal `UploadEndpoint` annotated with `jakarta.ws.rs` (`@Path("/upload")`, `@POST`, multipart consume) using `jakarta.inject.Inject`. Verify by deploying the JAR to the 6.4.13 author `WEB-INF/lib`, restarting, and confirming from the log and a test request that `/.rest/upload` is registered and dispatched while the public instance is unaffected.
- [ ] 2.3 Add the `hip-api` GitHub Actions workflow that builds with Maven on push to `production` and scps the JAR to the 6.4.13 author `webapps/magnoliaAuthor/WEB-INF/lib/` only; check and align the existing `hip-module` workflow's target path with the 6.4.13 Tomcat bundle; add a README documenting build, deployment, endpoint, authentication, roles and folder prerequisites. Verify the workflow YAML builds in CI (test run) and the README steps can be followed on the author instance.

## 3. Request parsing, validation and asset creation

- [ ] 3.1 Implement multipart parsing of `image`, `caption`, `date` and `dam-folder`: extract the filename from the `image` part, stream the image to a bounded temp file enforcing `maxUploadSize`, read text parts as UTF-8, and delete the temp file on every path. Verify with unit tests (`mvn test`) and author-instance requests covering missing `image`/`dam-folder`, missing filename (400), and oversized image (413).
- [ ] 3.2 Implement content-only MIME detection with Tika and validation: accept raster `image/*` excluding SVG, ignore the declared Content-Type, reject non-image/SVG with 415; rely on DAM 6's builder enrichment for the stored `jcr:mimeType` and image dimensions, verifying they agree with the content-detected type. Verify by uploading JPG, PNG, GIF, WebP, SVG, PDF and text samples (including mismatched extensions) to the author instance and checking 201/415 responses and stored `jcr:mimeType`/width/height metadata.
- [ ] 3.3 Implement date, caption and `dam-folder` validation: strict `YYYY-MM-DD` date parsing (invalid → 400), optional caption/date handling, strict `jcr:<uuid>` parsing and DAM folder resolution (malformed/non-folder → 400, unknown → 404), and the folder activation-status check (never published → 409 `folder-not-published`, nothing created). Verify with unit tests and author-instance requests for each case against published and unpublished folders.
- [ ] 3.4 Implement asset creation through the DAM 6.0.11 API as the authenticated user: `JcrFolder.createAsset()` builder with filename, content stream and specified size, caption via metadata attributes; await the `AssetBuildResult.pendingUploadJob()`, take the `JcrAsset`; when `date` is supplied override `mgnl:created` with `NodeTypes.Created.set(node, user, calendar)` and reset `mgnl:lastModified` via `NodeTypes.LastModified.update(node)`; save the session; roll back (delete asset) on failure. Verify in the Assets app that the asset opens with the correct metadata (unique node name, original `fileName`, extension, size, MIME type, width/height, caption), that a repeated filename gets a unique node name while the original is untouched, and that the images page shows the caption and supplied date.
- [ ] 3.5 Implement the success response (201 JSON with `id`, `path`, `name`, `fileName`, `mimeType`, `date`, `caption`, `link` — using the hash-fingerprinted DAM 6 link) and JSON error mapping for 400/403/404/409/413/415/500. Verify every response shape and status with curl against the author instance, including a JCR `AccessDeniedException` mapped to 403 for a user without folder write and the `fileName` vs unique `name` behaviour on collision.

## 4. Publication, rollback and documentation

- [ ] 4.1 Implement publication after creation using `CommandsManager.executeCommand("default", "publish", ...)` with `repository=dam`, the new asset's `uuid` and `recursive=false`, returning success only after the command succeeds. Verify an uploaded asset on a published folder is activated on author and visible in the public images page and DAM.
- [ ] 4.2 Implement rollback: on publication failure delete the created asset and save, returning 502 `publication-failed`; also roll back on unexpected errors after creation (500). Verify by inducing a publication failure (e.g. public instance unavailable or receiver rejection) that the response is 502 and no asset remains in the author folder, and that the normal path still returns 201.
- [ ] 4.3 Document the final API contract (request fields, auth, responses, error codes, folder/role prerequisites, rollback semantics) in the `hip-api` README. Verify the documented curl examples run as written against the author instance.

## 5. Images page date resolution

- [ ] 5.1 Update `templates/pages/hip-images-page.ftl` to resolve each asset's date from `mgnl:created`, falling back to `jcr:created`, removing the `dc:date` lookup while keeping formatting, sorting and pagination unchanged. Verify on the author instance that an asset uploaded via the new API displays and sorts by its supplied date, an asset without `mgnl:created` still uses `jcr:created`, and de/en labels and pagination are unaffected.
- [ ] 5.2 Update the `hip-module` README feature list to mention the image upload API and the `hip-api` repository. Verify the README lists the feature and references `hip-api`.

## 6. Integration verification

- [ ] 6.1 Walk through every scenario in `specs/image-upload-api/spec.md` end-to-end on the author/public instances with the technical user, including auth/URI/folder permission failures, all validation errors, unique naming, caption/date, success response, publication, rollback, and public visibility of the published asset. Verify every scenario passes and record any deviation.
- [ ] 6.2 Walk through the `images-page` delta scenarios (asset with `mgnl:created`, asset without it) and re-check the images page shell, caption escaping, ordering and pagination. Verify both scenarios pass.
- [ ] 6.3 Verify deployment and rollback: deploy the `hip-api` JAR and the updated `hip-module` to the 6.4.13 author/public instances via the documented/CI steps, restart author, confirm `/.rest/upload` works on author and is absent on public; remove the JAR and confirm the endpoint is gone after restart. Verify with requests/logs before and after removal.

## Workflow follow-up

- Archive the change after review and merge are complete.
- Verify the archived specs exist under `openspec/specs/` (`image-upload-api` created, `images-page` updated) and the change directory is archived.
