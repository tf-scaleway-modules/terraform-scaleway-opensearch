# Proposal

## Why

There is no reusable, secure-by-default module for Scaleway Managed OpenSearch in the organisation: teams hand-write `scaleway_opensearch_deployment` with inline passwords, a public endpoint by default and no validation of the arguments that force replacement. This change creates the module in the same shape and with the same input names as `scaleway-rdb`.

## What Changes

- Add the module `scaleway-opensearch` creating one `scaleway_opensearch_deployment` (OpenSearch version, node type, node count, volume, admin user name and password, optional private network attachment, tags, region, project).
- Private network first: no `private_network` is rejected unless `public_endpoint = true` (explicit opt-in).
- Validate every input before the provider sees it and warn at plan time when Dashboards stays public although a private network is attached.
- Data safety: the provider makes `password` and `user_name` replace the deployment, so the module sets `lifecycle { ignore_changes = [password] }`: editing the password input never destroys the deployment and its data; the rotation path is documented.
- Outputs: `project_id`, `deployment_id`, `deployment_region`, `private_endpoint`, `public_endpoint`, `dashboard_host`.
- Ship unit tests (mock provider), an integration fixture with `run.sh`, `examples/minimal`, `examples/complete`, README, `SECURITY.md`, `TESTING.md` and the repository kit with CI jobs `validate:opentofu` (incl. `tofu test`), `validate:terraform`, `validate:examples`, `validate:tflint`, `security:trivy` and `test:integration:scaleway`, mirrored in GitHub workflows.
- **Semver**: initial release, `v1.0.0` (`terraform-versioning`).
- **What lands in state**: the admin password (sensitive, plaintext) because provider 2.93.0 has no write-only password argument on `scaleway_opensearch_deployment` (source-verified in design.md). `DEVIATION(terraform-security)`, listed in `SECURITY.md`: anyone who can read the state is effectively the OpenSearch admin. Everything else in state is non-secret.
- No existing input or output changes (new repository).

## Capabilities

### New Capabilities
- `module-contract`: supported OpenTofu/Terraform and provider versions, no provider/backend block, input and output list, password handling and its state exposure, examples, CI, integration suite and testing documentation.
- `deployment`: the OpenSearch deployment resource, its sizing and identity inputs and their validation, which arguments replace the deployment and how a password edit is kept non-destructive.
- `network-access`: private network attachment, the public-endpoint opt-in guard, the Dashboards exposure warning and the endpoint outputs.

### Modified Capabilities

None (the repository has no specs yet).

## Impact

- New files only: `versions.tf`, `variables.tf`, `main.tf`, `locals.tf`, `checks.tf`, `outputs.tf`, `tests/`, `examples/{minimal,complete}`, `README.md`, `SECURITY.md`, `TESTING.md`, `.trivyignore.yaml`, CI files.
- Dependency: provider `scaleway/scaleway ~> 2.91`; OpenTofu/Terraform `>= 1.11.0`.
- Cost: real deployments bill while they exist; Phase C uses the smallest node for minutes and destroys it.
