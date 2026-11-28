# module-contract Specification

## Purpose
Defines the tool and provider versions, the input and output contract, the secret handling, the examples and the test and CI suites of the OpenSearch module, so consumers can pin a tag and rely on it.

## Requirements

### Requirement: Supported tool and provider versions
The module SHALL declare `required_version = ">= 1.11.0"` and the provider `scaleway/scaleway` with constraint `~> 2.91` in `versions.tf`, the first release whose provider reconciles the endpoints when `private_network` is added or removed. Both OpenTofu and Terraform SHALL accept the module at that floor; no OpenTofu-only construct is used.

#### Scenario: Older OpenTofu or Terraform
- **WHEN** the module is initialised with OpenTofu or Terraform older than 1.11.0
- **THEN** initialisation fails on the `required_version` constraint

#### Scenario: Provider constraint
- **WHEN** the module is initialised
- **THEN** the `scaleway/scaleway` provider is selected within `~> 2.91`

#### Scenario: Terraform consumer
- **WHEN** the module and each example under `examples/` are initialised with `terraform init -backend=false` and checked with `terraform validate`
- **THEN** validation succeeds, exactly as with OpenTofu

### Requirement: No provider or backend configuration
The module SHALL NOT contain a `provider` block or a `backend` block; the caller configures the Scaleway provider. Provider blocks exist only in `examples/*/providers.tf` and `tests/integration/providers.tf`.

#### Scenario: Caller owns the provider
- **WHEN** a caller uses the module
- **THEN** the provider configuration comes from the caller and the module only declares `required_providers`

### Requirement: Required and optional inputs
The module SHALL expose 12 inputs, of which exactly `name`, `opensearch_version`, `node_type` and `admin_user_password` (all `string`) are required; every other input has a default. Inputs are named like `scaleway-rdb`: `private_network` (object), `public_endpoint` (bool), `admin_user` (object), `admin_user_password`.

#### Scenario: Only required inputs set
- **WHEN** the caller sets `name`, `opensearch_version`, `node_type`, `admin_user_password` and `public_endpoint = true`
- **THEN** the inputs are accepted

#### Scenario: Missing required input
- **WHEN** the caller omits `name`, `opensearch_version`, `node_type` or `admin_user_password`
- **THEN** the configuration is rejected because the variable has no value

#### Scenario: Undeclared input
- **WHEN** the caller sets `password`, `private_network_id`, `allow_public_endpoint` or `node_amount`
- **THEN** the configuration is rejected because the variable is not declared

### Requirement: Input defaults
Optional inputs SHALL default to `null` (`admin_user`, `private_network`, `project_id`, `region`), `false` (`public_endpoint`), `1` (`node_count`), `[]` (`tags`) and `{ type = "sbs_5k", size_in_gb = 5 }` (`volume`).

#### Scenario: Defaults
- **WHEN** the caller sets only the required inputs plus `public_endpoint = true`
- **THEN** one node with a 5 GB `sbs_5k` volume, no tags, the default user name and the provider's region and project are used

### Requirement: Password handling and state exposure
`admin_user_password` SHALL be `sensitive = true`, have no default, and be at least 12 characters long with an uppercase letter, a lowercase letter, a digit and a special character. It SHALL NOT be `ephemeral`: `scaleway_opensearch_deployment` has no write-only password argument in provider 2.93.0, so it lands in state (`DEVIATION(terraform-security)`).

#### Scenario: Short password
- **WHEN** the caller sets `admin_user_password = "Short1!"`
- **THEN** the plan is rejected with "admin_user_password must be at least 12 characters long."

#### Scenario: Missing character class
- **WHEN** the caller sets `admin_user_password = "alllowercase123"`
- **THEN** the plan is rejected with "admin_user_password must contain an uppercase letter, a lowercase letter, a digit and a special character."

#### Scenario: Password never printed
- **WHEN** a plan or apply is shown
- **THEN** the value is displayed as `(sensitive value)` and no output exposes it

#### Scenario: Documented exposure
- **WHEN** a consumer reads `SECURITY.md` and the README
- **THEN** the password is stated to be in state in plaintext, state readers are said to be effectively the OpenSearch admin, an encrypted remote backend is required and the rotation path is given

### Requirement: Outputs
The module SHALL expose exactly the outputs `project_id`, `deployment_id`, `deployment_region`, `private_endpoint`, `public_endpoint` and `dashboard_host`, each with a description, none sensitive and none containing the password.

#### Scenario: Output list
- **WHEN** the module is applied
- **THEN** exactly those six outputs exist

### Requirement: Input validation of identifiers
`project_id`, when set, SHALL be a lowercase hexadecimal UUID and `region`, when set, SHALL match `^[a-z]{2}-[a-z]{3}$`.

#### Scenario: Invalid project id
- **WHEN** `project_id = "my-project"`
- **THEN** the plan is rejected with "project_id must be a valid UUID (lowercase hexadecimal)."

#### Scenario: Invalid region
- **WHEN** `region = "Paris"`
- **THEN** the plan is rejected with "region must look like fr-par."

### Requirement: Examples configure the provider
Each directory under `examples/` SHALL hold `providers.tf` with the `provider "scaleway"` block, `versions.tf` with `required_providers`, `main.tf` and `outputs.tf`. No provider block appears in the module root or in an example's `main.tf`; examples take the password from a variable without default.

#### Scenario: Provider block placement
- **WHEN** `examples/complete/main.tf` is read
- **THEN** it contains no `provider` block and the provider block is in `examples/complete/providers.tf`

#### Scenario: Example validates
- **WHEN** `tofu init -backend=false && tofu validate` runs in each example
- **THEN** it succeeds

### Requirement: CI validation and scan jobs
`.gitlab/release.yml` SHALL define `validate:opentofu` (including `tofu test`), `validate:terraform`, `validate:examples`, `validate:tflint` and `security:trivy` (`trivy config` and `trivy fs` with `.trivyignore.yaml`, version equal to the `mise.toml` pin), all listed in the `needs:` of `create:release` (the integration job as `optional: true`); `validate:examples` also covers `tests/integration`; the GitHub workflows run the same checks.

#### Scenario: Failing unit test
- **WHEN** a merge request breaks a test in `tests/main.tftest.hcl`
- **THEN** `validate:opentofu` fails and the release job cannot start

#### Scenario: Broken example
- **WHEN** an example no longer validates
- **THEN** `validate:examples` fails before merge

#### Scenario: Misconfiguration found
- **WHEN** trivy reports a MEDIUM or higher finding
- **THEN** the job fails unless `.trivyignore.yaml` lists it with a justification

### Requirement: Integration suite
`tests/integration/` SHALL hold a runnable fixture (`main.tf`, `providers.tf`, `variables.tf`, `run.sh`) that applies the module, asserts server-side with the `scw` CLI, requires `plan -detailed-exitcode` to exit 0, destroys on exit and lists leftovers by prefix `tfmod-opensearch-it-<suffix>` without deleting by prefix. `mise run test-integration` runs it in owner mode and, when `SCW_ACCESS_KEY_LEAST` and `SCW_SECRET_KEY_LEAST` are set, in least-privilege mode.

#### Scenario: Least-privilege keys absent
- **WHEN** `mise run test-integration` runs without `SCW_ACCESS_KEY_LEAST`
- **THEN** the owner run executes and the output says the least-privilege run was SKIPPED

#### Scenario: Run interrupted
- **WHEN** an assertion fails or the run receives INT or TERM after the apply
- **THEN** the exit trap destroys the fixture and the run exits non-zero

#### Scenario: Destroy fails
- **WHEN** the destroy in the trap fails
- **THEN** the run exits non-zero and prints the listing of leftovers by prefix

#### Scenario: Missing credentials
- **WHEN** `SCW_ACCESS_KEY`, `SCW_SECRET_KEY` or `SCW_DEFAULT_PROJECT_ID` is unset
- **THEN** `run.sh` stops before any API call naming the missing variable

#### Scenario: Password in logs
- **WHEN** the run completes
- **THEN** the password, generated at run time and passed only as `TF_VAR_admin_user_password`, appears in no captured stdout, stderr, human-readable plan or `tofu show` text, and never in a command line

### Requirement: Private path applied before release
`mise run test-examples` SHALL apply `examples/complete` (private network, smallest sizes) with `MODE=complete tests/integration/run.sh`, assert the API endpoint is private only, require an empty second plan and destroy.

#### Scenario: Release preparation
- **WHEN** a release is prepared
- **THEN** `mise run test-examples` has passed and the README compatibility table records it

### Requirement: Integration job in CI
`.gitlab/integration.yml`, included from `.gitlab-ci.yml`, SHALL define `test:integration:scaleway`, which does not run (`when: never`) unless `SCW_ACCESS_KEY`, `SCW_SECRET_KEY` and `SCW_DEFAULT_PROJECT_ID` are set, runs on release tags and schedules only, uses `resource_group: scaleway-sandbox`, a `timeout` well above create plus destroy and installs tofu with checksum verification.

#### Scenario: Variables not configured
- **WHEN** a pipeline runs on a project without the Scaleway CI variables
- **THEN** the job is not created and the pipeline stays green

#### Scenario: Release tag with variables
- **WHEN** a `vX.Y.Z` tag pipeline runs with the variables set
- **THEN** the job runs once at a time per sandbox and the release waits for it

### Requirement: Testing and compatibility documentation
`TESTING.md` SHALL describe the unit suite, the integration suite (modes, credentials, cost) and how to run both. The README compatibility table SHALL record, per release, which examples and the integration fixture were applied, on which provider, OpenTofu and Terraform versions, and the date. `SECURITY.md` SHALL list the least-privilege permission sets.

#### Scenario: Release table
- **WHEN** a release is prepared
- **THEN** the README table names `examples/complete` and the fixture, the versions they ran on and the date

#### Scenario: Least-privilege documented
- **WHEN** a reader opens `SECURITY.md`
- **THEN** it lists the Scaleway permission sets of the least-privilege run, or states that none was available
