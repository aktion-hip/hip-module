# Design

## Context

See `proposal.md` for motivation and `specs/image-upload-api/spec.md` plus the `images-page` delta for requirements.

- Target: Magnolia 6.4.13 Tomcat bundle, Java 17, Jakarta EE 10. `hip-module` is a resource-only light module copied by CI to `webapps/magnoliaAuthor/modules/hip-module` and `webapps/magnoliaPublic/modules/hip-module`. Note: the existing light-module workflow currently targets a `magnolia-6.3.3` folder path; the deployment paths must be checked and aligned with the running 6.4.13 instance.
- Light modules cannot contain Java/JAX-RS classes or register servlets/filters. Magnolia's REST Integration 4.0.11 dispatches `/.rest/*` through `RestDispatcherServlet` and registers endpoint definitions from `restEndpoints` YAML (`implementationClass` / custom definition class). The 6.4 REST line compiles against `jakarta.ws.rs` and `jakarta.inject` (Jakarta EE 10; `javax.ws.rs` is the older 6.3 line).
- `magnolia-rest-services` 4.0.11 (part of the preconfigured bundles) brings RESTEasy 6.2.19's multipart provider (`resteasy-multipart-provider`) and the built-in `POST /.rest/import/v1` endpoint, which consumes `MultipartFormDataInput` from `org.jboss.resteasy.plugins.providers.multipart`; this is the proven multipart path on 6.4. Magnolia's `multipartRequest` filter bypasses `/.rest` URIs.
- DAM 6.0.11 stores assets in the `dam` workspace as `mgnl:asset` (primary type extending `nt:hierarchyNode` → `mix:created`) with a `jcr:content` child (`mgnl:resource`). The `mgnl:asset` CND still declares residual property definitions, the writable `caption` property, and the writable `mgnl:created`/`mgnl:lastModified` mixins (`NodeTypes.Created.set(node, user, date)` accepts a supplied date); `jcr:created` is protected/auto-created by `mix:created` and cannot be set. DAM 6 exposes programmatic creation and metadata update APIs used by the Assets app: `JcrFolder.createAsset()` builds an asset (`withFileName`, `withContent`, `withFileContent`, `withSpecifiedSize`, `withMetadataAttributes`, `build()` → `AssetBuildResult(asset, pendingUploadJob)`), persists binaries through binary management (the default JCR policy writes `jcr:data` and records `mgnl:binaryReference`), and enriches metadata (MIME type via Tika, image width/height via `ImageMetadataProvider`, `fileName`, `extension`, `size`); `Asset.WithMutableMetadata.mergeMetadata` accepts core metadata such as `caption`.
- Publishing 4.0.7 provides the `default:publish` command (`info.magnolia.publishing.command.PublicationCommand`), configured under `/modules/publishing-core/commands/default/publish`; it accepts `repository` (workspace), `path` or `uuid`, and `recursive`, and validates write permission on the published nodes. `CommandsManager.executeCommand("default", "publish", params)` wraps the params in a `SimpleContext` that delegates sessions and user to the current `MgnlContext`, so it runs as the request user. Publishing a node whose parent path is absent on public is rejected by the receiver.
- `dc:date` is not a standard DAM property, and the previous images-page verification found the `dc:` namespace is not registered in the repository. `hip-images-page` reads raw JCR properties (`asset["dc:date"]`, `asset["jcr:created"]`, `caption`, `asset.@uuid`) and resolves the configured folder by `jcr:<uuid>` via `cmsfn.contentById(uuid, "dam")`.

## Goals / Non-Goals

**Goals:**
- One authenticated multipart POST that validates, creates the DAM asset with caption and supplied date, and publishes it to public before reporting success.
- Self-contained Java module `hip-api` (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`) built against Magnolia 6.4.13 and deployed to the author instance only; `hip-module` stays a pure light module.
- Use DAM 6's programmatic asset creation API instead of hand-writing asset JCR structure, so binary management and metadata enrichment match the Assets app.
- `hip-images-page` resolves the displayed/sorted date from `mgnl:created` (fallback `jcr:created`).
- Clear, testable contract for success, validation failures, permission failures, and publication failure with rollback.

**Non-Goals:**
- No light-module-only implementation, no REST Tools dependency, no custom authentication headers/login handler (HTTP Basic only).
- No automatic publishing of unpublished ancestor DAM folders and no folder auto-creation; the target folder must exist and be published.
- No overwrite of existing assets, no idempotency key, no batch/multiple-image uploads, no update/delete operations, no renditions/thumbnails, no `dc:date` support.
- No custom binary storage configuration; the default JCR binary policy applies (the builder API also supports external binary stores if configured later).
- No deployment of the Java module to the public instance; no changes to existing `hip-module` dialogs/sites beyond the images-page template date lookup.

## Decisions

### 1. Java module `hip-api` (new Maven repo), self-contained JAR, author-only
- New Maven repository `hip-api`: `groupId` `org.elbe.hip.cms`, `artifactId` `hip-api`, `version` `1.0.0-SNAPSHOT`, `packaging` `jar`, name `HIP API`, description `HIP REST API`.
- POM imports BOM `info.magnolia.bundle:magnolia-bundle-parent:6.4.13` (`type pom`, `scope import`), which pins Java 17, REST 4.0.11, DAM 6.0.11, publishing 4.0.7, RESTEasy 6.2.19, Tika 2.4.1-magnolia, Jakarta EE 10, JUnit 5 and Mockito. Dependencies (compile scope; only this project's classes are packaged into the JAR): `info.magnolia:magnolia-core`, `info.magnolia.rest:magnolia-rest-integration`, `org.jboss.resteasy:resteasy-multipart-provider`, `info.magnolia.dam:magnolia-dam-api`, `info.magnolia.dam:magnolia-dam-jcr`, `info.magnolia.publishing:magnolia-publishing-core`, `jakarta.ws.rs:jakarta.ws.rs-api`, `jakarta.inject:jakarta.inject-api`, `javax.jcr:jcr`, `org.apache.tika:tika-core`, `org.apache.commons:commons-lang3`, `commons-io:commons-io`, `org.slf4j:slf4j-api`; test scope `org.junit.jupiter:junit-jupiter`, `org.mockito:mockito-core`. Repository `https://nexus.magnolia-cms.com/repository/public`. Build plugins: `maven-compiler-plugin` with `<release>17</release>`, `maven-surefire-plugin` for JUnit 5; resources filtering for `META-INF/magnolia/*`.
- `META-INF/magnolia/hip-api.xml` module descriptor declaring name `hip-api` and dependencies on the modules whose services it uses (`rest-integration`, `dam-jcr`, `publishing-core` — verify the exact module dependency names/versions against the instance during the spike).
- Endpoint registration YAML lives in the JAR: `src/main/resources/hip-api/restEndpoints/upload.yaml`. It uses a custom definition class extending `info.magnolia.rest.registry.ConfiguredEndpointDefinition` (like `ImportEndpointDefinition`) that sets `UploadEndpoint`, with a `maxUploadSize` property (default `10485760`); YAML overrides it if needed (`class: ...UploadEndpointDefinition`, `maxUploadSize: ...`). Keeping the YAML out of `hip-module` means the public instance, which receives the light module but not the JAR, never sees a dangling endpoint definition.
- Endpoint class: `UploadEndpoint extends AbstractEndpoint<UploadEndpointDefinition>`, `@Path("/upload")`, `@POST`, `@Consumes(MediaType.MULTIPART_FORM_DATA)`, `@Produces(MediaType.APPLICATION_JSON)` using `jakarta.ws.rs.*` annotations and `jakarta.inject.Inject`; `@Inject` constructor taking the definition plus `CommandsManager` and other components resolved by Magnolia's component provider (no request state in fields; instance is a singleton). URL: `/<context>/.rest/upload`.
- CI in `hip-api`: GitHub Actions builds with Maven and scp's the JAR to the 6.4.13 author webapp's `WEB-INF/lib/` only (reusing existing deployment secrets). Updating the JAR requires an author restart; the light module remains hot-reloadable. The existing `hip-module` workflow's target path must be checked/updated for the 6.4.13 installation.
- Alternatives considered: light module-only (impossible — no Java classes); REST Tools (not bundled, not an upload tool); converting `hip-module` to a Maven JAR (churns the existing light-module clone/deploy flow); putting endpoint YAML in `hip-module` (dangling definition on public); hand-writing `mgnl:asset`/`jcr:content`/`jcr:data` nodes (replaces DAM 6's binary management and metadata enrichment; the builder API is the supported route).

### 2. Authentication and authorization
- HTTP Basic through Magnolia's stock `LoginFilter`/`BasicLogin`; no custom login handler. `URISecurityFilter` enforces the URI ACL on `/.rest/*`.
- The technical user needs (a) a role granting URI access to `/.rest/upload*` (e.g. `rest-admin` or a dedicated role configured in the Security app) and (b) write/read permission on the target DAM folder and its assets in the `dam` workspace. Document this in `hip-api`'s README; operational setup is manual unless later bootstrapped.
- The endpoint executes entirely in the authenticated user's `MgnlContext` (no `doInSystemContext`), so JCR ACLs are enforced on folder lookup, asset creation, and publication. `AccessDeniedException`/permission failures map to 403.
- 401 responses for missing/invalid credentials and URI-level 403s are produced by Magnolia's filters and may carry no JSON body; endpoint-detected errors return the JSON error shape. HTTPS is required in production because Basic sends credentials in clear text.

### 3. Multipart parsing, validation, and upload size
- Method parameter `MultipartFormDataInput` (RESTEasy 6.2.19, same as `ResteasyImportEndpoint`). One `image` file part, text parts `caption`, `date`, `dam-folder`.
- Filename extraction from the `image` part's `Content-Disposition` (same approach as `ResteasyImportEndpoint.resolveFileName`), stripping any client path and normalizing; missing/blank → 400. Text parts read as UTF-8 strings; declared Content-Type of the image part is ignored for validation.
- Image part bytes are streamed to a temporary file with a hard limit of `maxUploadSize` bytes (abort above it → delete temp, 413). Buffering to a temp file decouples the code from RESTEasy multipart part order/streaming behaviour, bounds memory, and lets the same content be reused for detection and asset creation. Temp file deleted in `finally`.
- MIME detection from content only via Apache Tika (`Tika.detect(InputStream)`, no filename hint); accept if the detected type starts with `image/` and is not `image/svg+xml` (other vector image types Tika may report are treated the same way — verify with samples). Rejected content → 415.
- `date`: strict `YYYY-MM-DD` (`DateTimeFormatter` with strict resolver); invalid → 400; supplied → start of day in `ZoneId.systemDefault()` as a `Calendar`; omitted/blank → upload time.
- `dam-folder`: strict `jcr:<uuid>` (regex/`ItemKey.from` with provider `jcr`); malformed → 400; resolve via `JcrAssetProvider.getFolder(ItemKey)` (`AssetProviderRegistry.getProviderById("jcr")`), which returns `JcrFolder`; unknown/outside root → 404; resolved item is an asset, not a folder → 400.
- `maxUploadSize` default 10 MB (`10 * 1024 * 1024`), read from `UploadEndpointDefinition` populated by the endpoint YAML.

### 4. Asset creation through the DAM 6 API
- Resolve the target `JcrFolder` from the `dam-folder` identifier, in the request user's session (`MgnlContext.getJCRSession(DamConstants.WORKSPACE)` / the provider's context).
- Pre-check the target folder is published: read `NodeTypes.Activatable.getActivationStatus(folderNode)`; `NOT_ACTIVATED` or `MARK_DELETED` → 409 `folder-not-published` before creating anything. `ACTIVATED`/`MODIFIED` proceed (the node exists on public). This is an author-side heuristic; publication failure is still handled below.
- Create the asset with DAM 6's builder:
  - `folder.createAsset().withFileName(filename).withContent(Files.newInputStream(tempFile)).withSpecifiedSize(size)`; when `caption` is non-blank add `.withMetadataAttributes(Map.of(Asset.CoreMetadataConstants.CAPTION, caption))`; call `.build()`.
  - Await `AssetBuildResult.pendingUploadJob().join()` and handle failures (rollback/500); take `JcrAsset asset = result.asset()`.
  - The builder performs unique validated node naming (`photo.jpg` → `photo-1.jpg` on collision, as in the Assets app), creates `mgnl:asset` + `jcr:content` (`mgnl:resource`), persists the binary through the binary management policy (default JCR policy writes `jcr:data` and records `mgnl:binaryReference`), sets `name` = base name of the assigned node name and `fileName` = the supplied uploaded filename, extracts the MIME type and image dimensions from the content, and sets `mgnl:created`/`mgnl:lastModified` to the upload time. The endpoint does not write `jcr:data`, width/height, or `mgnl:binaryReference` itself.
  - If the request supplied `date`, override the creation date after building: `NodeTypes.Created.set(asset.getNode(), currentUserName, suppliedCalendar)`, then `NodeTypes.LastModified.update(asset.getNode())` so `mgnl:created` is the supplied date and `mgnl:lastModified` stays the upload time. If `date` was omitted/blank, keep the upload time. `mgnl:createdBy` is the current (technical) user.
  - Save the asset node's session; on any failure after node creation delete the asset node and save (rollback).
- The date is stored only in `mgnl:created`; `jcr:created` remains repository-assigned upload time; no `dc:date` and no namespace registration.
- Note for the response: on collision the node name (and `name`/`path`) is unique while the stored `fileName` metadata remains the uploaded filename, matching the Assets app.

### 5. Publication and rollback
- After saving, execute Magnolia's catalog command via `CommandsManager.executeCommand("default", "publish", params)` with `repository = "dam"`, `uuid = asset.getIdentifier()`, `recursive = false`. `CommandsManager` overlays params onto the command context and `MgnlCommand` populates `BaseRepositoryCommand`/`PublicationCommand` setters; `PublicationCommand` validates write permission on the collected node and sends it to the configured receivers using the server's publishing configuration.
- On any publication exception (receiver unreachable, rejected, missing receiver, lock, etc.): delete the newly created asset node in the author `dam` workspace and save (best-effort rollback; log rollback failures), then return 502 Bad Gateway with error code `publication-failed`. If rollback itself fails, log and return 500/502 with the asset id in the message for manual cleanup.
- Alternatives considered: calling `Sender`/`PublicationCommand` directly (bypasses catalog config/receivers); invoking an HTTP call to a publish endpoint (duplicates authentication/config); publishing before saving (asset not visible to command session); requiring manual publishing (rejected — upload should publish).

### 6. Response and error mapping
- Success: `201 Created` JSON: `id` = asset `ItemKey` (`jcr:<uuid>`), `path` = node path in `dam`, `name` = actual asset node name (unique on collision), `fileName` = stored file name (the uploaded filename; may differ from the node name on collision), `mimeType` = detected MIME type, `date` = stored `mgnl:created` formatted `YYYY-MM-DD`, `caption` = stored caption (empty string when absent), `link` = original asset URL via `asset.getLink()` / `JcrAssetProvider.getLink(asset)` (context-aware and hash-fingerprinted, e.g. `/magnoliaAuthor/dam/jcr:<uuid>/photo.jpg.<hash>.jpg`).
- Errors detected by the endpoint: JSON `{ "error": "<code>", "message": "<text>" }`:
  - 400: missing/empty `image` or `dam-folder`, missing filename, malformed `dam-folder`, resolved target not a folder, invalid `date`, invalid request fields (`bad-request`, `invalid-date`, `invalid-folder`, `missing-image`, `missing-filename`).
  - 403: JCR `AccessDeniedException` on folder lookup/create/publish (`forbidden`); URI-level 403 from the filter may have no body.
  - 404: folder UUID not found (`folder-not-found`).
  - 409: folder never published (`folder-not-published`).
  - 413: image part exceeds `maxUploadSize` (`payload-too-large`).
  - 415: detected content is not an accepted raster image, including SVG (`unsupported-image`); a non-multipart request is rejected by JAX-RS with 4xx (framework response, body may not use the JSON error shape).
  - 500: unexpected failure (`internal-error`), after rollback.
  - 502: publication failed (`publication-failed`), after rollback.
- 401 is produced by the login/URI filter for missing or bad Basic credentials (possibly empty body).

### 7. Images page date resolution
- In `templates/pages/hip-images-page.ftl`, replace the `asset["dc:date"]` lookup with `asset["mgnl:created"]`, keeping the existing `?is_date` check, fallback to `asset["jcr:created"]`, `YYYY-MM-DD` formatting, sort key, and pagination unchanged.
- Update the `images-page` spec requirement "Asset date resolution and display" (already in this change's delta). Existing assets without `mgnl:created` keep showing `jcr:created`; existing assets that have `mgnl:created` will display that value — verify the resulting dates on the author instance before merging.

## Verification Spikes

Resolve on the author instance during implementation; results feed the tasks' verification steps:

- Presence and versions of `magnolia-rest-integration` 4.0.11, `magnolia-rest-services`/`resteasy-multipart-provider` (RESTEasy 6.2.19) and `magnolia-publishing-core` 4.0.7 in the 6.4.13 bundle; author JVM is Java 17; Maven access to the Magnolia Nexus repository; the existing CI workflow's target path vs. the 6.4.13 Tomcat location.
- Endpoint YAML packaged in the JAR is picked up by REST Integration 4.0.11; `UploadEndpointDefinition` binding of `maxUploadSize`; path resolves to `/.rest/upload`; Jakarta annotations/dispatch work.
- Multipart behaviour with the technical user: multiple parts/order, filename extraction, UTF-8 caption, >10 MB rejection (413) and temp file cleanup; RESTEasy 6.2.19/Tomcat limits do not interfere.
- DAM 6.0.11 builder behaviour: unique node naming, stored `name`/`fileName`/extension/size/MIME/width/height/caption, `mgnl:binaryReference`/`jcr:data` under the default JCR binary policy, `pendingUploadJob` completion/failure, `mgnl:created` override and `mgnl:lastModified` reset; metadata appears correctly in the Assets app.
- Tika content-only detection for JPG/PNG/GIF/WebP/SVG/PDF (with and without matching filename extensions).
- `mgnl:created` presence/type on existing assets; images page rendering before/after the template change; sort order with supplied dates.
- `default:publish` on a DAM asset as a folder-scoped technical user; activation-status pre-check on published vs unpublished folders; publish failure behaviour (public offline/rejected) and rollback deletion; published asset visible on the public images page.
- Basic auth and permissions: 401 for missing/bad credentials; 403 for missing URI permission and for a user without write ACL on the folder; role setup required.
- JAR deployment to the 6.4.13 author `WEB-INF/lib` (only author) and restart behaviour; public instance unaffected.

## Risks / Trade-offs

- **DAM 6 binary persistence is async / pluggable**: `build()` returns a `pendingUploadJob` future; the default JCR policy completes synchronously and writes `jcr:data` + `mgnl:binaryReference`, but an external binary store could fail or complete later. → Await the future before saving/publishing; on failure roll back and return 500; verify on the instance.
- **DAM 6 derives MIME type with a filename hint** (`Tika.detect(stream, fileName)`) while validation uses content only; for image content the magic bytes normally win, but an ambiguous file could be stored with a different type than validated. → Spike mismatched-extension samples; if it matters, recheck the stored `jcr:mimeType` after creation or override via metadata.
- **Image dimension extraction depends on DAM 6's `ImageMetadataProvider`** (JPEG/PNG/GIF/WebP/TIFF parsers; other rasters may lack width/height). → Verify accepted formats; if dimensions are absent the asset still renders via its original URL on the images page.
- **Partial publication with multiple receivers** (one receiver succeeds, another fails → command throws, author asset is rolled back): → Single public receiver is the deployment shape; log receiver errors; document manual reconciliation if multi-receiver publishing is added later.
- **Folder activation-status heuristic can be stale** (author says activated, public content missing/rejected): → Publication command failure still triggers rollback and 502; editors may need to republish the folder.
- **Rollback failures leave an orphan asset**: → Best-effort delete in the same session; log with asset id and return 500/502 with the id for manual cleanup.
- **Temp file disk usage**: → Bound by maxUploadSize; delete temp file in `finally` on all paths (the builder consumes a fresh stream; the temp file remains owned by the endpoint).
- **Declared Content-Type ignored**: → Clients sending correct or wrong types are treated by actual bytes; a mislabeled non-image is rejected 415, which is the intended security posture.
- **`fileName` vs node name on collision**: DAM 6's builder keeps the uploaded `fileName` metadata while the node name is uniquified; response `name`/`path` carry the unique name, `fileName` the uploaded name. → Documented in the spec/design; callers should use `id`/`name`/`path` as the created asset identity.
- **Existing assets' displayed dates may change** when `mgnl:created` exists and differs from `jcr:created`: → Verify on author instance before deploy; fallback preserves old behaviour for assets without `mgnl:created`.
- **Basic credentials over plain HTTP**: → Require HTTPS on the author instance; credentials belong to a least-privilege technical user (URI scope `/.rest/upload*` only, DAM folder ACL only).
- **Java module deployment needs a restart and a second build pipeline**: → JAR-only artifact, author-only copy, new `hip-api` workflow; light-module template change stays independently deployable. The existing workflow targets a 6.3.3 path; confirm/update it for the 6.4.13 instance.
- **`mgnl:lastModified` reset**: DAM 6's builder sets `mgnl:created` and `mgnl:lastModified` to the upload time; when a supplied date overrides `mgnl:created`, an explicit `NodeTypes.LastModified.update` keeps Modification Date = upload time. If an operator prefers Modification Date = supplied date, remove that call.

## Migration Plan

- Create the `hip-api` repo (`org.elbe.hip.cms:hip-api:1.0.0-SNAPSHOT`) with the Maven POM targeting Magnolia 6.4.13, the endpoint, definition, module descriptor and `restEndpoints/upload.yaml`; add a GitHub Actions workflow building and deploying the JAR to the 6.4.13 author `WEB-INF/lib/` only.
- On the author instance: create/confirm the technical user, role URI access for `/.rest/upload*`, and DAM folder write ACL; ensure the target DAM folder (and ancestors) is published.
- Deploy the `hip-api` JAR and restart the author instance; verify the endpoint registers at `/.rest/upload`.
- Check/update the existing `hip-module` workflow path for the 6.4.13 Tomcat bundle; deploy the updated `hip-module` light module (template date lookup) and verify images page dates.
- End-to-end verification: upload a JPEG with caption and date via Basic auth, confirm asset metadata, publication to public, images-page display, and the error/rollback scenarios.
- Rollback: remove the `hip-api` JAR from author `WEB-INF/lib` and restart (endpoint disappears); revert the template change via light-module deploy. Existing uploaded assets remain in the DAM with their `mgnl:created` date; no data migration needed.

## Open Questions

- Whether the technical user receives the built-in `rest-admin` role or a dedicated role limited to `/.rest/upload*` is an operational choice in the Security app (dedicated role recommended).
