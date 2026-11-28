# Tasks

## 1. Contract files

- [x] 1.1 Write `versions.tf` (`>= 1.11.0`, `scaleway/scaleway ~> 2.91`) and `variables.tf` (12 inputs, descriptions, types, validations of the specs, `admin_user_password` sensitive without default and not ephemeral); verify `tofu fmt -check -recursive`, `tofu init -backend=false && tofu validate`, `terraform init -backend=false && terraform validate`
- [x] 1.2 Write `main.tf` (`scaleway_opensearch_deployment.this`, dynamic `private_network` block, precondition for the public opt-in, `lifecycle { ignore_changes = [password] }`, `DEVIATION(terraform-security)` comment), `locals.tf` (endpoint objects), `checks.tf` (`public_dashboard`), `outputs.tf` (6 outputs); verify `tofu validate` and `tflint --recursive`

## 2. Unit tests

- [x] 2.1 Write `tests/main.tftest.hcl` (mock provider): minimal plan and defaults, private plan, one rejected-input run per validation (`name`, `opensearch_version`, `node_type`, `node_count`, `volume.type`, `volume.size_in_gb`, `admin_user.name`, `admin_user_password` length and classes, `tags`, `project_id`, `region`, `private_network.pn_id`), the precondition run, the `public_dashboard` check run, endpoint output runs, and the password-edit run (apply with password A, plan with B: no replacement, password unchanged); verify `tofu test` passes

## 3. Examples and documentation

- [x] 3.1 Write `examples/minimal` (public, `public_endpoint = true`) and `examples/complete` (VPC + private network, `node_count` variable default 3, `sbs_15k`, tags, admin name, password variable without default), each with `providers.tf`, `versions.tf`, `main.tf` (no provider block) and `outputs.tf`; verify `tofu init -backend=false && tofu validate` and `terraform` equivalents in both, and no `provider` in any `examples/*/main.tf`
- [x] 3.2 Rewrite `README.md` (features, quick start, input reference, replacement/in-place/ignored table, password and state exposure and rotation path, Dashboards note, compatibility matrix with an applied-examples table) with the terraform-docs block and a `.terraform-docs.yml`; verify `pre-commit run -a` leaves no diff
- [x] 3.3 Rewrite `SECURITY.md` (what lands in state, state readers are admin, rotation, network exposure, least-privilege permission sets or "none available") and verify it matches the final inputs

## 4. Integration suite, scanners and CI

- [x] 4.1 Write `tests/integration/{main.tf,providers.tf,variables.tf,run.sh}` per design (runtime password via `TF_VAR_admin_user_password`, trap on EXIT INT TERM, S1 log proof, S2 leftover listing only, S3 suffix, S5 no secret in argv); verify `bash -n`, `shellcheck`, `tofu -chdir=tests/integration init -backend=false && tofu validate`, and that `run.sh` without credentials stops naming the missing variable
- [x] 4.2 Add `trivy` to `mise.toml` (pin), the `mise run test-integration` and `scan` tasks, `.trivyignore.yaml`; verify `trivy config .` and `trivy fs .` exit 0
- [x] 4.3 Update `.gitlab/release.yml` (`tofu test` in `validate:opentofu`, `validate:examples`, `security:trivy`, `create:release` needs), `.gitlab/global.yml` (`TRIVY_VERSION`, `TOFU_VERSION`, `SCW_VERSION`, stages incl. `test`), all equal to `scaleway-redis` (kit alignment K), `.gitlab/integration.yml` and `.gitlab-ci.yml` include, and `.github/workflows/{ci,release}.yml` equivalents; verify `pre-commit run -a` (check-yaml) and read the rules against the `terraform-repo-gitlab-ci` scenarios
- [x] 4.4 Write `TESTING.md` (unit suite, integration suite, modes, credentials, cost, running locally) and verify every command matches `mise.toml`

## 5. Verification

- [x] 5.1 Run `tofu fmt -check -recursive`, `tofu init -backend=false && tofu validate` (root, every example, `tests/integration`), the same with `terraform` (root and examples), `tflint --init && tflint --recursive`, `tofu test`, `trivy config .`, `trivy fs .`, `bash -n` and `shellcheck` on scripts, `pre-commit run -a`, `mise run spec-validate`; all green, output reported as-is

## 6. Real-account tests (approved; billed)

- [x] 6.1 Run `mise run test-integration` in owner mode (credentials from `mise.local.toml`, fr-par, smallest node and volume, `scw searchdb node-types list` and `versions list` for valid values); verify PASS, empty second plan, endpoint smoke call, and an empty `scw` leftover listing by prefix; least mode reports SKIPPED
- [x] 6.2 Apply `examples/complete` with `node_count = 1` (local state, gitignored): `tofu apply`, `tofu plan -detailed-exitcode` exits 0, `tofu destroy` always, then the leftover listing (deployment, private network, VPC) is empty; fix any non-empty second plan in the module
- [x] 6.3 Fill the README compatibility table (examples and fixture applied, provider / OpenTofu / Terraform versions, date); verify `pre-commit run -a` stays clean

## 7. Final security gate

- [x] 7.1 Make the `public_dashboard` check input-based with a plan-mode test; fix stale names (AGENTS.md, SECURITY.md); add `MODE=complete` and `mise run test-examples`; separate INT/TERM traps in `run.sh`; neutral `examples/complete` defaults; least-privilege permission sets and CI variable scoping in `SECURITY.md` and `TESTING.md`; verify `tofu test`, `shellcheck`, `pre-commit` twice and `mise run spec-validate`

- [x] 7.2 Commit subject reads as the CHANGELOG line (git-cliff generates `CHANGELOG.md` at release): "Create a Scaleway OpenSearch deployment on a private network or an opt-in public endpoint, with an admin password edit that never replaces it"; README and `SECURITY.md` carry the what-lands-in-state description

## Workflow follow-up

- Commit subject: "Create a Scaleway OpenSearch deployment on a private network or an opt-in public endpoint, with an admin password edit that never replaces it".
- Regenerate the changelog with `mise run changelog` at release and tag `v1.0.0`.
