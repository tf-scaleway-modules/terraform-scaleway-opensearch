# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                        OPENSEARCH DEPLOYMENT RESOURCE                        ║
# ║                                                                              ║
# ║  One Scaleway Managed OpenSearch deployment.                                 ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

resource "scaleway_opensearch_deployment" "this" {
  name       = var.name
  version    = var.opensearch_version
  node_type  = var.node_type
  node_count = var.node_count
  region     = var.region
  project_id = var.project_id
  tags       = var.tags

  # Admin user: both are ForceNew in the provider and never read back.
  user_name = try(var.admin_user.name, null)
  # DEVIATION(terraform-security): the provider has no write-only password
  # argument, so the password lands in the state (see SECURITY.md).
  password = var.admin_user_password

  volume {
    type       = var.volume.type
    size_in_gb = var.volume.size_in_gb
  }

  dynamic "private_network" {
    for_each = var.private_network != null ? [var.private_network] : []
    content {
      private_network_id = private_network.value.pn_id
    }
  }

  lifecycle {
    # password is ForceNew: without this, editing the input would destroy the
    # deployment and its data. It only seeds the first password.
    ignore_changes = [password]

    precondition {
      condition     = var.private_network != null || var.public_endpoint
      error_message = "attach a private network or set public_endpoint = true."
    }
  }
}
