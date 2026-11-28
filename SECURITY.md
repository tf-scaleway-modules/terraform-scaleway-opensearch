# Security

## Reporting a vulnerability

Do not open a public issue. Report it privately through
[GitHub private vulnerability reporting](https://github.com/tf-scaleway-modules/terraform-scaleway-opensearch/security/advisories/new).
See the [organization security policy](https://github.com/tf-scaleway-modules/.github/blob/main/SECURITY.md)
for scope and response times.

## What lands in state

| Item | In state | In plan file | Mitigation |
|------|----------|--------------|------------|
| `admin_user_password` | **Yes** (sensitive, plaintext): `scaleway_opensearch_deployment` has no write-only (`password_wo`) argument in provider 2.93.0 (checked in the provider source). `DEVIATION(terraform-security)` | Yes | Anyone who can read the state is effectively the OpenSearch admin: use an encrypted remote backend with restricted access and no broad read role; supply the value through `TF_VAR_admin_user_password` or a secrets manager, never a committed file; rotate it in the console/API (see below) |
| `admin_user.name`, `opensearch_version`, `node_type`, `volume`, `tags`, `private_network` | Yes (not secret) | Yes | None needed |
| `endpoints`, `public_dashboard_url` | Yes (host names, no credentials) | Yes | None needed |

State must be stored encrypted with restricted access. `*.tfstate*`, `*.tfvars` and plan files must never be committed. Plan files hold the password too (and the provider also keeps write-only values of any other resource in a saved plan): treat plan files and state as secrets, never persist, upload or attach them to CI artifacts.

## Password rotation

The deployment resource replaces the deployment (and its data) when `password` changes, so the module ignores later edits of `admin_user_password`. To rotate: change the password in the Scaleway console or with `scw searchdb user update`, update your secret store, and leave the module input alone. A `scaleway_opensearch_user` with the write-only `password_wo` / `password_wo_version` arguments manages additional users without any password in state. The password stored in the state goes stale after a rotation, which is harmless: it is never read back.

## Network exposure

The OpenSearch API is private when `private_network` is set. Without it the API is public and the module requires `public_endpoint = true`. Scaleway keeps the OpenSearch Dashboards URL (`dashboard_host`) public even with a private network: it is protected by the deployment credentials only, and the `public_dashboard` check warns about it. Treat the Dashboards login as internet-facing: strong password, no shared account.

## Least-privilege permission sets

Names verified with `scw iam permission-set list` (2026-11-28). No least-privilege key set exists for this repository yet, so the least-privilege run prints SKIPPED; whether these sets are sufficient is therefore not yet exercised.

| Use | Permission sets |
|-----|-----------------|
| The module alone (deployment, public endpoint) and `tests/integration` | `SearchDBFullAccess` |
| The module with an existing private network | `SearchDBFullAccess` and `PrivateNetworksReadOnly` |
| `examples/complete` (creates the VPC and private network too) | `SearchDBFullAccess`, `VPCFullAccess` and `PrivateNetworksFullAccess` |

Scope the policy to the target project, never the organisation. Plan with `SearchDBReadOnly`, apply with `SearchDBFullAccess` (separate keys for plan and apply).

## CI secrets

`SCW_ACCESS_KEY`, `SCW_SECRET_KEY` (and the `_LEAST` pair) and `SCW_DEFAULT_PROJECT_ID` are secrets of the GitHub environment `scaleway-sandbox` (used by `.github/workflows/integration.yml`), restricted to `main` and `v*` tags, so pull requests never read them. They are never defined in the repository.
