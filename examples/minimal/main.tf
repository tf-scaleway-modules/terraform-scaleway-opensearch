# Minimal example: one single-node deployment on a public endpoint (opt-in).
# Prefer examples/complete, which attaches a private network.

variable "admin_user_password" {
  description = "Password of the admin user (12+ characters with upper, lower, digit and special). Set TF_VAR_admin_user_password; it lands in the state, so use an encrypted backend."
  type        = string
  sensitive   = true
}

module "opensearch" {
  source = "../../"

  name               = "my-opensearch"
  opensearch_version = "2.0"
  node_type          = "SEARCHDB-SHARED-2C-8G"

  admin_user_password = var.admin_user_password

  # No private network: the API is public, which must be acknowledged.
  public_endpoint = true
}
