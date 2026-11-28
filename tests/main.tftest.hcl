# Unit tests: mock provider, no account, no network beyond `init`.

mock_provider "scaleway" {
  mock_resource "scaleway_opensearch_deployment" {
    defaults = {
      id                   = "fr-par/11111111-2222-3333-4444-555555555555"
      public_dashboard_url = ""
      endpoints            = []
    }
  }
}

variables {
  name                = "test-search"
  opensearch_version  = "2.0"
  node_type           = "SEARCHDB-SHARED-2C-8G"
  admin_user_password = "Abcdefgh1!xyz"
  public_endpoint     = true
}

# ------------------------------------------------------------------------------
# Happy paths
# ------------------------------------------------------------------------------

run "minimal_defaults" {
  command = plan

  assert {
    condition = (
      scaleway_opensearch_deployment.this.node_count == 1 &&
      scaleway_opensearch_deployment.this.volume[0].type == "sbs_5k" &&
      scaleway_opensearch_deployment.this.volume[0].size_in_gb == 5 &&
      length(scaleway_opensearch_deployment.this.private_network) == 0 &&
      scaleway_opensearch_deployment.this.user_name == null &&
      length(scaleway_opensearch_deployment.this.tags) == 0
    )
    error_message = "Defaults: one node, 5 GB sbs_5k, no private network, default user name, no tags"
  }
}

run "full_inputs" {
  command = plan

  variables {
    admin_user      = { name = "search_admin" }
    node_count      = 3
    volume          = { type = "sbs_15k", size_in_gb = 50 }
    tags            = ["env=prod", "team=data"]
    project_id      = "99999999-2222-3333-4444-555555555555"
    region          = "fr-par"
    private_network = { pn_id = "fr-par/11111111-2222-3333-4444-555555555555" }
  }

  assert {
    condition = (
      scaleway_opensearch_deployment.this.user_name == "search_admin" &&
      scaleway_opensearch_deployment.this.node_count == 3 &&
      scaleway_opensearch_deployment.this.volume[0].type == "sbs_15k" &&
      scaleway_opensearch_deployment.this.volume[0].size_in_gb == 50 &&
      scaleway_opensearch_deployment.this.private_network[0].private_network_id == "fr-par/11111111-2222-3333-4444-555555555555" &&
      scaleway_opensearch_deployment.this.region == "fr-par"
    )
    error_message = "Every input must reach the deployment"
  }
}

run "private_network_with_bare_uuid" {
  command = plan

  variables {
    public_endpoint = false
    private_network = { pn_id = "11111111-2222-3333-4444-555555555555" }
  }

  assert {
    condition     = scaleway_opensearch_deployment.this.private_network[0].private_network_id == "11111111-2222-3333-4444-555555555555"
    error_message = "A bare UUID is accepted and sent as is"
  }

  # Dashboards stays public next to a private network: the check warns.
  expect_failures = [check.public_dashboard]
}

# ------------------------------------------------------------------------------
# Data safety: a password edit never replaces the deployment
# ------------------------------------------------------------------------------

run "password_seed" {
  command = apply

  variables {
    admin_user_password = "FirstPassw0rd!seed"
  }
}

run "password_edit_is_ignored" {
  command = plan

  variables {
    admin_user_password = "SecondPassw0rd!edit"
  }

  assert {
    condition     = scaleway_opensearch_deployment.this.password == "FirstPassw0rd!seed"
    error_message = "A changed admin_user_password must be ignored after creation (it would replace the deployment)"
  }
}

# ------------------------------------------------------------------------------
# Outputs
# ------------------------------------------------------------------------------

run "outputs_public" {
  command = apply

  override_resource {
    target = scaleway_opensearch_deployment.this
    values = {
      id                   = "fr-par/11111111-2222-3333-4444-555555555555"
      public_dashboard_url = "dash.example.scw.cloud"
      endpoints = [
        {
          id                 = "e1"
          public             = true
          private_network_id = ""
          services = [
            { name = "api-opensearch", port = 9200, url = "api.example.scw.cloud" },
            { name = "ui-dashboard", port = 443, url = "dash.example.scw.cloud" },
          ]
        },
      ]
    }
  }

  assert {
    condition = (
      output.deployment_id == "fr-par/11111111-2222-3333-4444-555555555555" &&
      output.public_endpoint.host == "api.example.scw.cloud" &&
      output.public_endpoint.port == 9200 &&
      output.private_endpoint == null &&
      output.dashboard_host == "dash.example.scw.cloud"
    )
    error_message = "Public deployment: public_endpoint set, private_endpoint null, dashboard_host set"
  }
}

run "outputs_private" {
  command = apply

  variables {
    public_endpoint = false
    private_network = { pn_id = "11111111-2222-3333-4444-555555555555" }
  }

  override_resource {
    target = scaleway_opensearch_deployment.this
    values = {
      id                   = "fr-par/11111111-2222-3333-4444-555555555555"
      public_dashboard_url = ""
      endpoints = [
        {
          id                 = "e2"
          public             = false
          private_network_id = "11111111-2222-3333-4444-555555555555"
          services = [
            { name = "api", port = 9200, url = "10-0-0-5.example.scw.cloud" },
          ]
        },
      ]
    }
  }

  assert {
    condition = (
      output.private_endpoint.host == "10-0-0-5.example.scw.cloud" &&
      output.public_endpoint == null &&
      output.dashboard_host == null
    )
    error_message = "Private deployment: private_endpoint set, public_endpoint and dashboard_host null"
  }

  expect_failures = [check.public_dashboard]
}

run "outputs_no_endpoints" {
  command = apply

  assert {
    condition     = output.private_endpoint == null && output.public_endpoint == null && output.dashboard_host == null
    error_message = "Without endpoints every endpoint output is null"
  }
}

# ------------------------------------------------------------------------------
# Guard and check
# ------------------------------------------------------------------------------

run "public_endpoint_must_be_explicit" {
  command = plan

  variables {
    public_endpoint = false
  }

  expect_failures = [scaleway_opensearch_deployment.this]
}

run "check_public_dashboard_warns_at_plan" {
  command = plan

  variables {
    public_endpoint = false
    private_network = { pn_id = "11111111-2222-3333-4444-555555555555" }
  }

  expect_failures = [check.public_dashboard]
}

run "check_public_dashboard_acknowledged" {
  command = plan

  variables {
    public_endpoint = true
    private_network = { pn_id = "11111111-2222-3333-4444-555555555555" }
  }
}

run "check_public_dashboard_silent_without_private_network" {
  command = plan
}

# ------------------------------------------------------------------------------
# Rejected inputs, one run per validation
# ------------------------------------------------------------------------------

run "reject_name" {
  command = plan
  variables { name = "Search_Prod" }
  expect_failures = [var.name]
}

run "reject_version" {
  command = plan
  variables { opensearch_version = "latest" }
  expect_failures = [var.opensearch_version]
}

run "reject_node_type" {
  command = plan
  variables { node_type = "" }
  expect_failures = [var.node_type]
}

run "reject_node_count_zero" {
  command = plan
  variables { node_count = 0 }
  expect_failures = [var.node_count]
}

run "reject_node_count_fraction" {
  command = plan
  variables { node_count = 1.5 }
  expect_failures = [var.node_count]
}

run "reject_volume_type" {
  command = plan
  variables { volume = { type = "lssd" } }
  expect_failures = [var.volume]
}

run "reject_volume_size" {
  command = plan
  variables { volume = { size_in_gb = 0 } }
  expect_failures = [var.volume]
}

run "reject_tag_without_value" {
  command = plan
  variables { tags = ["production"] }
  expect_failures = [var.tags]
}

run "reject_admin_user_name" {
  command = plan
  variables { admin_user = { name = "1admin" } }
  expect_failures = [var.admin_user]
}

run "reject_short_password" {
  command = plan
  variables { admin_user_password = "Short1!" }
  expect_failures = [var.admin_user_password]
}

run "reject_password_without_special" {
  command = plan
  variables { admin_user_password = "Abcdefghij12345" }
  expect_failures = [var.admin_user_password]
}

run "reject_password_without_digit" {
  command = plan
  variables { admin_user_password = "Abcdefghijkl!!" }
  expect_failures = [var.admin_user_password]
}

run "reject_password_without_upper" {
  command = plan
  variables { admin_user_password = "abcdefgh1!xyz" }
  expect_failures = [var.admin_user_password]
}

run "reject_password_without_lower" {
  command = plan
  variables { admin_user_password = "ABCDEFGH1!XYZ" }
  expect_failures = [var.admin_user_password]
}

run "reject_project_id" {
  command = plan
  variables { project_id = "my-project" }
  expect_failures = [var.project_id]
}

run "reject_region" {
  command = plan
  variables { region = "Paris" }
  expect_failures = [var.region]
}

run "reject_private_network_pn_id" {
  command = plan
  variables { private_network = { pn_id = "my-network" } }
  expect_failures = [var.private_network]
}
