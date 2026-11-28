# network-access Specification

## Purpose
Defines how the deployment is reached: private network attachment, the explicit public-endpoint opt-in, the Dashboards exposure warning and the endpoint outputs.

## Requirements

### Requirement: Private network attachment
When `private_network` is not null the deployment SHALL have one `private_network` block with `private_network_id = private_network.pn_id`; when null, no block is set. `private_network` is an object `{ pn_id = string }`, so attributes can be added later without a major bump.

#### Scenario: Attached
- **WHEN** `private_network = { pn_id = "fr-par/<uuid>" }` and `public_endpoint = false`
- **THEN** the deployment is planned with that private network and the plan is accepted

#### Scenario: Not attached
- **WHEN** `private_network` is null and `public_endpoint = true`
- **THEN** the deployment has no `private_network` block

### Requirement: Private network id validation
`private_network.pn_id`, when set, SHALL be a lowercase UUID, optionally prefixed by a region (`fr-par/<uuid>`). The provider does not read the value back, so both forms give an empty second plan.

#### Scenario: Invalid id
- **WHEN** `private_network = { pn_id = "my-network" }`
- **THEN** the plan is rejected with "private_network.pn_id must be a UUID, optionally prefixed by the region (fr-par/<uuid>)."

### Requirement: Public endpoint is opt-in
The deployment SHALL fail a plan-time precondition when `private_network` is null and `public_endpoint` is `false`.

#### Scenario: Neither private nor opted in
- **WHEN** `private_network` is null and `public_endpoint = false`
- **THEN** the plan fails with "attach a private network or set public_endpoint = true."

#### Scenario: Explicit opt-in
- **WHEN** `private_network` is null and `public_endpoint = true`
- **THEN** the plan is accepted

#### Scenario: Private network with the flag
- **WHEN** `private_network` is set and `public_endpoint = true`
- **THEN** the plan is accepted and the flag only acknowledges that a public endpoint may exist

### Requirement: Dashboards exposure warning
A `check` block `public_dashboard` SHALL warn, from the inputs alone and therefore already on the create plan, when `private_network` is set and `public_endpoint` is `false`, because Scaleway always keeps Dashboards on a public URL next to a private API.

#### Scenario: Private API, public Dashboards
- **WHEN** `private_network` is set and `public_endpoint = false`
- **THEN** the plan, including the create plan, shows the warning "OpenSearch Dashboards stays reachable on a public URL although the API is private; it is protected by the deployment credentials only."

#### Scenario: No warning without private network
- **WHEN** `private_network` is null
- **THEN** the check passes silently

### Requirement: Endpoint outputs
`private_endpoint` and `public_endpoint` SHALL each be an object `{ host, port }` taken from the OpenSearch API service (`api` or `api-opensearch`) of the private or public endpoint, or `null` when absent; `dashboard_host` SHALL be the public Dashboards host name (no scheme) or `null`.

#### Scenario: Private deployment
- **WHEN** the deployment is attached to a private network
- **THEN** `private_endpoint` is set and `public_endpoint` is `null`

#### Scenario: Public deployment
- **WHEN** the deployment has no private network
- **THEN** `public_endpoint` is set and `private_endpoint` is `null`
