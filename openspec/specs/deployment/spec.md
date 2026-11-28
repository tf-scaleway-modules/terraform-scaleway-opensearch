# deployment Specification

## Purpose
Defines the OpenSearch deployment the module creates, its sizing and identity inputs, their validation, which changes replace the deployment and how a password edit stays non-destructive.

## Requirements

### Requirement: One OpenSearch deployment
The module SHALL create exactly one `scaleway_opensearch_deployment` with `name`, `version` (from `opensearch_version`), `node_type`, `node_count`, `volume`, `user_name` (from `admin_user.name`), `password` (from `admin_user_password`), `tags`, `region` and `project_id` taken from the inputs; no other resource is created.

#### Scenario: Minimal plan
- **WHEN** the caller sets the required inputs and `public_endpoint = true`
- **THEN** exactly one deployment is planned with `node_count = 1` and a 5 GB `sbs_5k` volume

#### Scenario: Null admin user
- **WHEN** `admin_user` is null or its `name` is null
- **THEN** `user_name` is not sent and the provider's default user name applies

### Requirement: Password edit never destroys the deployment
The deployment SHALL declare `lifecycle { ignore_changes = [password] }`. A change of `admin_user_password` after creation SHALL plan no change and no replacement. The documented rotation is to change the password in the Scaleway console or API (or with `scaleway_opensearch_user`), because the deployment resource would otherwise be replaced with all its data.

#### Scenario: Password input edited
- **WHEN** the deployment exists and `admin_user_password` changes to another valid value
- **THEN** the plan shows no change for the deployment

#### Scenario: Documented rotation
- **WHEN** a reader opens the README section on the password
- **THEN** it explains that the input only seeds the first password and how to rotate it without recreation

### Requirement: Name validation
`name` SHALL be 1 to 63 characters of lowercase letters, digits and hyphens, starting with a letter.

#### Scenario: Invalid name
- **WHEN** `name = "Search_Prod"`
- **THEN** the plan is rejected with "name must be 1-63 characters: lowercase letters, digits and hyphens, starting with a letter."

### Requirement: Version validation
`opensearch_version` SHALL match `major.minor` numeric form such as `2.0`.

#### Scenario: Invalid version
- **WHEN** `opensearch_version = "latest"`
- **THEN** the plan is rejected with "opensearch_version must be numeric major.minor, for example 2.0."

### Requirement: Node type validation
`node_type` SHALL be a non-empty string; the node catalog is not duplicated in the module.

#### Scenario: Empty node type
- **WHEN** `node_type = ""`
- **THEN** the plan is rejected with "node_type must not be empty."

### Requirement: Node count validation
`node_count` SHALL be an integer of at least 1.

#### Scenario: Zero nodes
- **WHEN** `node_count = 0`
- **THEN** the plan is rejected with "node_count must be an integer >= 1."

#### Scenario: Scale out in place
- **WHEN** `node_count` changes from 1 to 3 on an applied deployment
- **THEN** the plan shows an in-place update, not a replacement

### Requirement: Volume validation
`volume.type` SHALL be `sbs_5k` or `sbs_15k` and `volume.size_in_gb` SHALL be a positive integer.

#### Scenario: Unknown volume type
- **WHEN** `volume = { type = "lssd" }`
- **THEN** the plan is rejected with "volume.type must be sbs_5k or sbs_15k."

#### Scenario: Non-positive size
- **WHEN** `volume = { size_in_gb = 0 }`
- **THEN** the plan is rejected with "volume.size_in_gb must be a positive integer."

### Requirement: Admin user name validation
`admin_user.name`, when set, SHALL be 1 to 63 characters of letters, digits, `_` and `-`, starting with a letter.

#### Scenario: Invalid user name
- **WHEN** `admin_user = { name = "1admin" }`
- **THEN** the plan is rejected with "admin_user.name must start with a letter and contain only letters, digits, _ and - (1-63 characters)."

### Requirement: Tags format
`tags` SHALL be a list of `key=value` strings.

#### Scenario: Tag without value
- **WHEN** `tags = ["production"]`
- **THEN** the plan is rejected with "tags must be key=value strings without spaces."

### Requirement: Replacement is documented
The README SHALL state that changing `opensearch_version`, `node_type`, `volume`, `admin_user.name`, `region` or `project_id` replaces the deployment (data loss), while `name`, `tags`, `node_count` and `private_network` update in place and `admin_user_password` is ignored after creation.

#### Scenario: Reader checks upgrade impact
- **WHEN** a consumer reads the README "Changing an applied deployment" section
- **THEN** each input is listed as in place, replacing or ignored

### Requirement: Empty second plan
The module SHALL send every value in the form the server reads back so that a plan after apply is empty.

#### Scenario: Plan after apply
- **WHEN** `tofu plan -detailed-exitcode` runs right after a successful apply of the complete example
- **THEN** it exits 0
