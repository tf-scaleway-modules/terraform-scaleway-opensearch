# Testing

Two suites: unit tests that never contact Scaleway, and an integration fixture that applies the module to a real project (billed). Run the cheap checks first.

## Format, lint, validate

```sh
tofu fmt -check -recursive
tflint --init && tflint --recursive
tofu init -backend=false && tofu validate
for d in examples/*/ tests/integration/; do (cd "$d" && tofu init -backend=false && tofu validate); done
```

`pre-commit run -a` runs these hooks plus terraform-docs (README tables); `mise run scan` runs trivy as CI does.

## Unit tests

```sh
mise run test     # tofu test
```

`tests/main.tftest.hcl` uses `mock_provider "scaleway"` and needs no account. It covers defaults, every input reaching the deployment, one rejected-input run per validation, the public-endpoint guard, the `public_dashboard` check, the endpoint outputs and that a changed `admin_user_password` plans no replacement. CI runs it in the `validate-opentofu` job of `.github/workflows/ci.yml` and `release.yml`.

## Integration tests

`tests/integration/` applies the module in fr-par with the smallest sizes (one `SEARCHDB-SHARED-2C-8G` node, `sbs_5k`, 5 GB) and tag `purpose=module-test`. `MODE=owner|least tests/integration/run.sh` runs, with every output captured to a private temp directory:

1. plan to a file and apply;
2. server-side assertions with `scw searchdb deployment get` (ready, version, node type, count, volume, tags, public API endpoint);
3. one credentialed `_cluster/health` call (credentials read from stdin, never in argv);
4. `tofu plan -detailed-exitcode`, which must exit 0;
5. a check that the run-time generated password appears in no captured stdout, stderr, plan or show text (it is in the state by design, see SECURITY.md);
6. destroy on exit, also on failure, INT and TERM; a failed destroy fails the run and prints what is left;
7. a leftover LISTING of deployments and private networks named `tfmod-opensearch-it-<suffix>` (it never deletes by prefix).

`owner` uses `SCW_ACCESS_KEY` and `SCW_SECRET_KEY`; `least` uses `SCW_ACCESS_KEY_LEAST` and `SCW_SECRET_KEY_LEAST` and is skipped when they are unset. `SCW_DEFAULT_PROJECT_ID` is required. The private network path is covered by applying `examples/complete`.

The workflow `.github/workflows/integration.yml` only does something when `SCW_ACCESS_KEY`, `SCW_SECRET_KEY` and `SCW_DEFAULT_PROJECT_ID` exist (otherwise it shows the test job as skipped, with a `SKIPPED` warning). They are environment secrets of the GitHub environment `scaleway-sandbox` (Settings > Environments), with the environment secrets `SCW_ACCESS_KEY`, `SCW_SECRET_KEY` and `SCW_DEFAULT_PROJECT_ID` (and optionally `SCW_ACCESS_KEY_LEAST` and `SCW_SECRET_KEY_LEAST`), deployment branches and tags restricted to `main` and `v*` tags, pointing at a dedicated sandbox project. It runs on release tags, pushes to `main` that change `*.tf` or `tests/`, the weekly schedule and manual dispatch, **never on pull requests**, one run at a time (`concurrency: scaleway-sandbox`).

Treat plan files and state as secrets: `run.sh` keeps them in a private temp directory (mode 700) that is removed on exit; never persist, upload or attach them as CI artifacts.

### Running locally

Pass the credentials for the command only, from your secret store:

```sh
SCW_DEFAULT_PROJECT_ID=<project id> \
SCW_ACCESS_KEY=<access key> SCW_SECRET_KEY="$(secret-tool lookup ...)" \
  mise run test-integration
```

Cost: one node for roughly 10 to 25 minutes per run (a few cents to well under one euro). If a destroy fails, `run.sh` keeps its temp directory with the state and prints its path and the leftovers.

### Examples as tests

`examples/complete` is the private path (VPC, private network, API reachable on the private network only) and is applied before every release with `mise run test-examples` (`MODE=complete tests/integration/run.sh`, billed: one `SEARCHDB-SHARED-2C-8G` node, `sbs_5k` 5 GB, 20 to 40 minutes): apply, server-side assertions (ready, one node, tag, API endpoint on the private network and not public, `private_endpoint` output), `tofu plan -detailed-exitcode` which must exit 0, destroy and a leftover listing. Ask before running it.

Applied so far for v1.0.0: on 2026-11-28 `examples/complete` was applied by hand with the same shape (private network, one node, SHARED-2C-8G, `sbs_5k`): apply took 1207 s, the second plan exited 0 and the destroy left nothing. `MODE=complete` automates exactly that and passed on 2026-11-28 on its first run (14 min 11 s in total, second plan empty, `private_endpoint` and private-only API asserted, password in no captured output, no leftover under `tfmod-opensearch-it-1795872604`). The README compatibility table records which run applied what.
