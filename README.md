<p align="center">
  <img src="https://raw.githubusercontent.com/tf-scaleway-modules/.github/main/profile/assets/modules/tf-scaleway-opensearch-logo.png" alt="TF Scaleway OpenSearch" width="600">
</p>

# Scaleway OpenSearch Terraform Module

[![License: Apache 2.0][apache-shield]][apache]
[![OpenTofu | Terraform >= 1.11][terraform-badge]][terraform-url]
[![Scaleway provider ~> 2.91][scaleway-badge]][scaleway-url]
[![Latest release][release-badge]][release-url]
[![Pipeline status][pipeline-badge]][pipeline-url]
[![GitHub mirror][github-badge]][github-url]

A Terraform/OpenTofu module for one Scaleway Managed OpenSearch deployment (`scaleway_opensearch_deployment`), private network first, with validated inputs and a password edit that can never destroy your data.

## Features

- **Private network first**: attach a private network, or acknowledge a public API with `public_endpoint = true`; neither is rejected at plan time
- **Data safety**: editing `admin_user_password` after creation is ignored (the provider would replace the deployment); a documented rotation path replaces it
- **Validated inputs**: name, version, node count, volume, admin user, password strength, tags, UUIDs
- **In-place scaling**: `node_count`, `name`, `tags` and `private_network` change without recreation
- **Useful outputs**: deployment ID and region, private and public API endpoints as `{ host, port }`, Dashboards host

## Quick Start

### Prerequisites

- OpenTofu >= 1.11.0 or Terraform >= 1.11.0
- A Scaleway account with API credentials configured
- Scaleway provider `~> 2.91`
- An **encrypted remote state backend** (the admin password is stored in the state, see [Password and state](#password-and-state))

### Basic Usage

```hcl
module "opensearch" {
  source = "git::https://gitlab.com/leminnov/terraform/modules/scaleway-opensearch.git?ref=v1.0.0"

  name               = "my-search"
  opensearch_version = "2.0"
  node_type          = "SEARCHDB-SHARED-2C-8G"

  admin_user_password = var.admin_user_password # TF_VAR_admin_user_password, sensitive

  # No private network: the public API must be acknowledged
  public_endpoint = true
}
```

### Private network (recommended)

```hcl
resource "scaleway_vpc_private_network" "this" {
  name = "search-pn"
}

module "opensearch" {
  source = "git::https://gitlab.com/leminnov/terraform/modules/scaleway-opensearch.git?ref=v1.0.0"

  name               = "my-search"
  opensearch_version = "2.0"
  node_type          = "SEARCHDB-DEDICATED2-2C-8G"
  node_count         = 3
  volume             = { type = "sbs_15k", size_in_gb = 100 }
  tags               = ["managed_by=terraform"]

  admin_user          = { name = "search_admin" }
  admin_user_password = var.admin_user_password

  private_network = { pn_id = scaleway_vpc_private_network.this.id }
}
```

Connect from the private network to `module.opensearch.private_endpoint.host` on `private_endpoint.port` (https; the API returns a bare host name).

### Input reference

#### name

1 to 63 characters: lowercase letters, digits and hyphens, starting with a letter. Required: without a name the provider generates a random one per run.

#### opensearch_version

`major.minor`, for example `2.0` (`scw searchdb versions list`). The input is not called `version` because that name is reserved for modules.

#### node_type

For example `SEARCHDB-SHARED-2C-8G` or `SEARCHDB-DEDICATED2-2C-8G` (`scw searchdb node-types list`). The catalog is not duplicated in the module: an unknown value fails at apply.

#### admin_user and admin_user_password

`admin_user = { name = "..." }` sets the user name; `null` uses the provider default. `admin_user_password` is required, at least 12 characters with an uppercase letter, a lowercase letter, a digit and a special character, and sensitive. Provide it with `TF_VAR_admin_user_password`.

#### private_network and public_endpoint

`private_network = { pn_id = "<uuid>" }` (or `<region>/<uuid>`) exposes the OpenSearch API on that private network. Without it, `public_endpoint = true` is required. **OpenSearch Dashboards stays on a public URL even with a private network**: this is how Scaleway creates the deployment and cannot be closed from Terraform. It is protected by the deployment credentials only, and a `public_dashboard` check warns about it until you set `public_endpoint = true` to acknowledge it.

#### volume, node_count, tags, project_id, region

`volume` defaults to `{ type = "sbs_5k", size_in_gb = 5 }` (`sbs_15k` for more IOPS). `node_count` defaults to 1. `tags` are `key=value` strings. `project_id` and `region` default to the provider's.

### Changing an applied deployment

| Input | Effect |
|-------|--------|
| `name`, `tags`, `node_count`, `private_network` | updated in place, no data loss |
| `opensearch_version`, `node_type`, `volume`, `admin_user.name`, `region`, `project_id` | **replaces the deployment (data loss)**: snapshot first |
| `admin_user_password` | **ignored after creation** (`lifecycle { ignore_changes = [password] }`) |

`private_network` is not read back from the API: it is applied and kept, but a change made outside Terraform is not detected.

### Password and state

The Scaleway provider (2.93.0) has no write-only argument for the deployment password, so `admin_user_password` is stored **in the state** (sensitive, plaintext). Anyone who can read the state is effectively the OpenSearch admin: use an encrypted remote backend with restricted access, and never commit state, plan files or `*.tfvars`. See [SECURITY.md](SECURITY.md).

The password is only used to create the deployment. The provider would otherwise replace the deployment when it changes, so the module ignores later edits. To rotate it without recreation, change it in the Scaleway console or with `scw searchdb user update` (then update your secret store); a `scaleway_opensearch_user` resource with `password_wo` can manage additional users with a write-only password.

## Examples

- [Minimal](./examples/minimal/): single node on a public endpoint
- [Complete](./examples/complete/): VPC and private network, three nodes, `sbs_15k` volume, tags, named admin user

## Security Features

- Private network first, public endpoint is an explicit opt-in
- Password strength validated at plan time, sensitive everywhere, never in an output
- Password edits cannot destroy the deployment
- See [SECURITY.md](SECURITY.md) for what lands in state and the least-privilege notes

## Supported Resources

| Resource | Description |
|----------|-------------|
| `scaleway_opensearch_deployment` | The OpenSearch deployment |

## Testing and compatibility

`mise run test` runs the unit suite (mock provider, no account). `mise run test-integration` applies the module to a real Scaleway project (billed, see [TESTING.md](TESTING.md)). Applied before release:

| Release | Checked | Provider | OpenTofu | Terraform | Date |
|---------|---------|----------|----------|-----------|------|
| v1.0.0 | `examples/complete` via `mise run test-examples` (private network, 1 node; apply, server-side assertions, empty second plan, destroy) and `tests/integration` (owner run: apply, server-side assertions, credentialed call, empty second plan, destroy) | scaleway 2.93.0 | 1.13.10 | 1.17.2 (`validate` only) | 2026-11-28 |

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_scaleway"></a> [scaleway](#requirement\_scaleway) | ~> 2.91 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_scaleway"></a> [scaleway](#provider\_scaleway) | ~> 2.91 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [scaleway_opensearch_deployment.this](https://registry.terraform.io/providers/scaleway/scaleway/latest/docs/resources/opensearch_deployment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_admin_user"></a> [admin\_user](#input\_admin\_user) | Admin user of the deployment: `name` is its user name. `null`, or a `null` name, uses the default user name of the provider. Changing the name replaces the deployment (data loss). | <pre>object({<br/>    name = optional(string)<br/>  })</pre> | `null` | no |
| <a name="input_admin_user_password"></a> [admin\_user\_password](#input\_admin\_user\_password) | Password of the admin user, used only when the deployment is created (later changes are ignored, see the README for the rotation path). At least 12 characters with an uppercase letter, a lowercase letter, a digit and a special character. DEVIATION(terraform-security): the provider has no write-only argument for it, so it lands in the state: use an encrypted remote backend. Provide it with `TF_VAR_admin_user_password`, never in a committed file. | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the deployment. 1 to 63 characters: lowercase letters, digits and hyphens, starting with a letter. Changed in place. | `string` | n/a | yes |
| <a name="input_node_count"></a> [node\_count](#input\_node\_count) | Number of nodes. Changing it scales the deployment in place, without recreation or data loss. | `number` | `1` | no |
| <a name="input_node_type"></a> [node\_type](#input\_node\_type) | Node type, which sets CPU and RAM, for example `SEARCHDB-SHARED-2C-8G` or `SEARCHDB-DEDICATED2-2C-8G`. List the types offered with `scw searchdb node-types list`. Changing it replaces the deployment (data loss). | `string` | n/a | yes |
| <a name="input_opensearch_version"></a> [opensearch\_version](#input\_opensearch\_version) | OpenSearch version as `major.minor`, for example `2.0`. List the versions offered with `scw searchdb versions list`. Changing it replaces the deployment (data loss). | `string` | n/a | yes |
| <a name="input_private_network"></a> [private\_network](#input\_private\_network) | Private network of the deployment: `pn_id` is the private network ID (`<uuid>` or `<region>/<uuid>`) the OpenSearch API is exposed on. `null` keeps the API on a public endpoint, which requires `public_endpoint = true`. Added or removed in place. | <pre>object({<br/>    pn_id = string<br/>  })</pre> | `null` | no |
| <a name="input_project_id"></a> [project\_id](#input\_project\_id) | Scaleway Project ID (UUID) in which the deployment is created. `null` uses the default project of the provider configuration; the project actually used is exposed by the `project_id` output. Changing it replaces the deployment. | `string` | `null` | no |
| <a name="input_public_endpoint"></a> [public\_endpoint](#input\_public\_endpoint) | Acknowledges that the deployment is reachable on a public endpoint. Required (`true`) when `private_network` is null; with a private network it only silences the `public_dashboard` check, because Scaleway keeps OpenSearch Dashboards on a public URL. It changes no argument of the deployment. | `bool` | `false` | no |
| <a name="input_region"></a> [region](#input\_region) | Scaleway region in which the deployment is created (for example `fr-par`). `null` uses the region of the provider configuration. Changing it replaces the deployment. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the deployment, as `key=value` strings without spaces. Changed in place. | `list(string)` | `[]` | no |
| <a name="input_volume"></a> [volume](#input\_volume) | Volume of each node: `type` is `sbs_5k` or `sbs_15k` (IOPS class) and `size_in_gb` its size in GB. Changing either replaces the deployment (data loss). | <pre>object({<br/>    type       = optional(string, "sbs_5k")<br/>    size_in_gb = optional(number, 5)<br/>  })</pre> | <pre>{<br/>  "size_in_gb": 5,<br/>  "type": "sbs_5k"<br/>}</pre> | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_dashboard_host"></a> [dashboard\_host](#output\_dashboard\_host) | Public host name of OpenSearch Dashboards (no scheme, port 5601 over https), null when there is none. It stays public even with a private network. |
| <a name="output_deployment_id"></a> [deployment\_id](#output\_deployment\_id) | The ID of the deployment in the format `{region}/{id}`. |
| <a name="output_deployment_region"></a> [deployment\_region](#output\_deployment\_region) | The region where the deployment is created. |
| <a name="output_private_endpoint"></a> [private\_endpoint](#output\_private\_endpoint) | OpenSearch API on the private network as `{ host, port }` (`host` is the bare host name returned by the API, without scheme), null when the deployment has none. |
| <a name="output_project_id"></a> [project\_id](#output\_project\_id) | The ID of the Scaleway project of the deployment (the provider default project when the project\_id input is null). |
| <a name="output_public_endpoint"></a> [public\_endpoint](#output\_public\_endpoint) | OpenSearch API on the public network as `{ host, port }` (`host` is the bare host name returned by the API, without scheme), null when the deployment has none. |
<!-- END_TF_DOCS -->

## Contributing

### Prerequisites

This module uses [mise](https://mise.jdx.dev/) for tool management:

```bash
# Install mise (if not already installed)
curl https://mise.run | sh

# Install required tools
mise install

# Install pre-commit hooks
pre-commit install --install-hooks

# Register the OpenSpec standards stores (once per machine)
mise run spec-setup
```

Changes are planned with [OpenSpec](https://github.com/Fission-AI/OpenSpec): `openspec/specs/` is the module's current contract and [AGENTS.md](AGENTS.md) routes to the engineering standards. Behaviour changes, new inputs, outputs or resources go through a change proposal (`/openspec-propose`) before any code.

### Development Workflow

1. Fork the repository
2. Create a feature branch
3. Make your changes (behaviour changes start with a change proposal, see above)
4. Run validation:
   ```bash
   tofu fmt -recursive
   tofu validate
   mise run test
   mise run spec-validate
   ```
5. Pre-commit hooks will automatically run on commit
6. Submit a merge request

## License

Licensed under the Apache License, Version 2.0. See [LICENSE](LICENSE) for details.

Copyright 2026 - This module is independently maintained and not affiliated with Scaleway.

## Disclaimer

This module is provided "as is" without warranty of any kind. Always test in non-production environments first.

---

[apache-shield]: https://img.shields.io/badge/License-Apache%202.0-blue
[apache]: https://opensource.org/licenses/Apache-2.0
[terraform-badge]: https://img.shields.io/badge/OpenTofu%20%7C%20Terraform-%E2%89%A5%201.11-7B42BC
[terraform-url]: https://opentofu.org
[scaleway-badge]: https://img.shields.io/badge/Scaleway%20provider-~%3E%202.91-4F0599
[scaleway-url]: https://registry.terraform.io/providers/scaleway/scaleway/latest
[release-badge]: https://img.shields.io/gitlab/v/release/leminnov/terraform/modules/scaleway-opensearch?sort=semver&logo=gitlab
[release-url]: https://gitlab.com/leminnov/terraform/modules/scaleway-opensearch/-/releases
[pipeline-badge]: https://gitlab.com/leminnov/terraform/modules/scaleway-opensearch/badges/main/pipeline.svg
[pipeline-url]: https://gitlab.com/leminnov/terraform/modules/scaleway-opensearch/-/pipelines?ref=main
[github-badge]: https://img.shields.io/badge/GitHub-mirror-181717?logo=github
[github-url]: https://github.com/tf-scaleway-modules/terraform-scaleway-opensearch
