# Spec Delta

## MODIFIED Requirements

### Requirement: Asset date resolution and display
Each image's date SHALL be the asset's `mgnl:created` property when present, otherwise its `jcr:created` property, and SHALL be displayed in the format `YYYY-MM-DD`.

#### Scenario: Asset has a metadata date
- **WHEN** an asset has a `mgnl:created` property
- **THEN** that date is used for sorting and displayed as `YYYY-MM-DD`

#### Scenario: Asset has no metadata date
- **WHEN** an asset has no `mgnl:created` property
- **THEN** its `jcr:created` date is used for sorting and displayed as `YYYY-MM-DD`
