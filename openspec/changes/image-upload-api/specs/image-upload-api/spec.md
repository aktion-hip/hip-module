# Spec Delta

## Purpose

Lets an authenticated external producer upload a raster image, with a caption and date, into a DAM folder and publish it to the public instance in one HTTP request.

## ADDED Requirements

### Requirement: Upload endpoint
The system SHALL expose `POST /<context>/.rest/upload` on the author instance, accepting `multipart/form-data` requests and returning JSON responses.

#### Scenario: Endpoint accepts a multipart upload
- **WHEN** a client sends a `POST` request with `Content-Type: multipart/form-data` to `/<context>/.rest/upload` on the author instance
- **THEN** the request is handled by the image upload API

#### Scenario: Non-multipart request
- **WHEN** a client sends a request to the endpoint without a multipart form body
- **THEN** the request is rejected with a 4xx status and no asset is created

### Requirement: HTTP Basic authentication and permissions
Requests SHALL authenticate with HTTP Basic credentials of a technical Magnolia user. Missing or invalid credentials SHALL yield 401; an authenticated user lacking URI access to the endpoint or write permission on the target DAM folder SHALL yield 403.

#### Scenario: Valid credentials with permissions
- **WHEN** the request carries Basic credentials of a user with URI access to the endpoint and write permission on the target folder
- **THEN** authentication succeeds and the upload proceeds

#### Scenario: Missing or invalid credentials
- **WHEN** the request has no Basic credentials or the credentials are wrong
- **THEN** the response is 401 Unauthorized and no asset is created

#### Scenario: User lacks folder write permission
- **WHEN** the authenticated user has no write permission on the target DAM folder
- **THEN** the response is 403 Forbidden and no asset is created

#### Scenario: User lacks URI access
- **WHEN** the authenticated user has no URI permission for the upload endpoint
- **THEN** the response is 403 Forbidden and no asset is created

### Requirement: Request fields
The request SHALL accept the multipart parts `image` (file), `dam-folder`, `caption` and `date`. `image` and `dam-folder` SHALL be required; `caption` and `date` SHALL be optional.

#### Scenario: All fields supplied
- **WHEN** the request contains `image`, `dam-folder`, `caption`, and `date` parts
- **THEN** all supplied values are applied to the created asset

#### Scenario: Optional fields omitted
- **WHEN** the request contains only `image` and `dam-folder`
- **THEN** the upload succeeds with a blank caption and the upload time as the asset date

#### Scenario: Required field missing
- **WHEN** the request is missing the `image` or `dam-folder` part, or the `image` part is empty
- **THEN** the response is 400 Bad Request and no asset is created

### Requirement: DAM folder resolution
The `dam-folder` field SHALL identify an existing DAM folder by its `jcr:<uuid>` identifier.

#### Scenario: Valid folder identifier
- **WHEN** `dam-folder` is `jcr:<uuid>` of an existing DAM folder
- **THEN** the asset is created in that folder

#### Scenario: Malformed folder identifier
- **WHEN** `dam-folder` is not of the form `jcr:<uuid>`
- **THEN** the response is 400 Bad Request and no asset is created

#### Scenario: Folder does not exist
- **WHEN** `dam-folder` refers to a UUID that does not resolve to an existing DAM folder
- **THEN** the response is 404 Not Found and no asset is created

#### Scenario: Identifier is not a folder
- **WHEN** `dam-folder` resolves to a DAM asset rather than a folder
- **THEN** the response is 400 Bad Request and no asset is created

### Requirement: Folder published precondition
The target DAM folder MUST already be published to the public instance. If the folder has not been published, the endpoint SHALL reject the upload with 409 Conflict and error code `folder-not-published`, creating nothing.

#### Scenario: Published folder
- **WHEN** the target DAM folder has been published
- **THEN** the upload proceeds

#### Scenario: Unpublished folder
- **WHEN** the target DAM folder has not been published
- **THEN** the response is 409 Conflict with error code `folder-not-published` and no asset is created

### Requirement: Image validation
The uploaded image SHALL be validated by its detected content type, not by the declared Content-Type. The content MUST be a raster image (`image/*` excluding SVG); non-image and SVG content SHALL be rejected with 415 Unsupported Media Type.

#### Scenario: Raster image content
- **WHEN** the `image` part contains JPEG, PNG, GIF, WebP, or another raster image, regardless of the declared Content-Type
- **THEN** the upload proceeds and the detected MIME type is stored on the asset

#### Scenario: Non-image content
- **WHEN** the `image` part contains non-image content such as a PDF or text file
- **THEN** the response is 415 Unsupported Media Type and no asset is created

#### Scenario: SVG content
- **WHEN** the `image` part contains SVG content (`image/svg+xml`)
- **THEN** the response is 415 Unsupported Media Type and no asset is created

### Requirement: Upload size limit
The endpoint SHALL enforce a maximum image upload size with a default of 10 MB, configurable through the endpoint configuration. An upload exceeding the limit SHALL be rejected with 413 Payload Too Large.

#### Scenario: Upload within limit
- **WHEN** the image size is at most the configured maximum
- **THEN** the upload proceeds

#### Scenario: Upload exceeds limit
- **WHEN** the image size exceeds the configured maximum
- **THEN** the response is 413 Payload Too Large and no asset is created

### Requirement: Asset naming
The filename SHALL be taken from the `image` multipart part. The asset SHALL be created under a node name derived from that filename; on collision with an existing asset a unique node name SHALL be assigned instead of overwriting or failing. A missing filename SHALL yield 400.

#### Scenario: New filename
- **WHEN** the `image` part has a filename not present in the target folder
- **THEN** the asset is created with that filename as its node name

#### Scenario: Filename collision
- **WHEN** an asset with the same filename already exists in the target folder
- **THEN** the new asset is created under a unique node name (for example `photo-1.jpg`) and the existing asset is unchanged

#### Scenario: Missing filename
- **WHEN** the `image` part has no filename
- **THEN** the response is 400 Bad Request and no asset is created

### Requirement: DAM asset creation
A successful upload SHALL create a DAM asset in the target folder whose binary is the uploaded image and whose metadata includes filename, extension, size, detected MIME type, and image dimensions. The asset SHALL be attributed to the authenticating user.

#### Scenario: Asset created from upload
- **WHEN** a valid image is uploaded to a valid published folder
- **THEN** a new image asset exists in that folder with the uploaded bytes and populated filename, extension, size, MIME type, and width/height metadata

#### Scenario: Asset visible in Assets app
- **WHEN** the upload succeeds
- **THEN** the asset is listed in the target folder in the Magnolia Assets app and can be opened as an image

### Requirement: Caption
When a non-blank `caption` is supplied, the endpoint SHALL store it as the asset's `caption` property. When omitted or blank, the asset SHALL have a blank caption.

#### Scenario: Caption supplied
- **WHEN** the request contains a non-blank `caption`
- **THEN** the created asset's `caption` property equals the supplied value

#### Scenario: Caption omitted or blank
- **WHEN** the `caption` part is absent or blank
- **THEN** the created asset renders with a blank caption on the images page

### Requirement: Date
When supplied, `date` MUST be a valid `YYYY-MM-DD` date, stored as the asset's `mgnl:created` property at the start of that day in the server timezone. When omitted or blank, the upload time SHALL be used. An invalid date SHALL yield 400.

#### Scenario: Valid date
- **WHEN** the request contains `date` with value `2026-12-31`
- **THEN** the created asset's `mgnl:created` is 2026-12-31 at the start of that day in the server timezone and the images page displays `2026-12-31`

#### Scenario: Date omitted
- **WHEN** the `date` part is absent or blank
- **THEN** the created asset's `mgnl:created` is the upload time

#### Scenario: Invalid date
- **WHEN** the `date` part is not a valid date in `YYYY-MM-DD` form (for example `31.12.2026` or `2026-13-01`)
- **THEN** the response is 400 Bad Request and no asset is created

### Requirement: Publication
After creating the asset, the endpoint SHALL publish the new asset to the public instance. The upload SHALL only be reported successful after publication succeeds.

#### Scenario: Publication succeeds
- **WHEN** the asset is created in a published folder and publishing succeeds
- **THEN** the asset exists on the public instance in the same DAM folder and is shown by the public images page

#### Scenario: Publication fails
- **WHEN** publishing the created asset fails, for example because the public instance is unreachable or rejects it
- **THEN** the endpoint deletes the newly created asset from the author instance and returns 502 Bad Gateway with error code `publication-failed`

### Requirement: Success response
A successful upload SHALL return 201 Created with a JSON body describing the created asset.

#### Scenario: Successful response
- **WHEN** the upload, creation, and publication succeed
- **THEN** the response status is 201 and the JSON body contains `id` (`jcr:<uuid>`), `path`, `name`, `fileName`, `mimeType`, `date`, `caption`, and `link` for the created asset

#### Scenario: Unique name reflected
- **WHEN** a collision caused a unique node name to be assigned
- **THEN** `name` and `path` in the response reflect the unique node name and `fileName` reflects the stored file name of the created asset

### Requirement: Error responses
Errors detected by the endpoint SHALL return a JSON object containing `error` (stable code) and `message` (human-readable text) with the status defined in this capability. Rejections by Magnolia's request filters (401, URI-level 403) may return the status without a JSON body.

#### Scenario: Error body shape
- **WHEN** the endpoint rejects a request
- **THEN** the response body is JSON containing `error` and `message` fields and no asset remains created

#### Scenario: Unexpected failure
- **WHEN** an unexpected server error occurs while creating or publishing the asset
- **THEN** the response is 500 Internal Server Error with error code `internal-error` and no asset remains created
