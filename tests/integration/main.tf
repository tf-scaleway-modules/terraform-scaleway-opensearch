# Lean fixture of the module: one node, smallest volume, public endpoint (so a
# single credentialed call can prove the password works). The private network
# path is exercised by examples/complete.

module "opensearch" {
  source = "../.."

  name               = "tfmod-opensearch-it-${var.suffix}"
  opensearch_version = "2.0"
  node_type          = "SEARCHDB-SHARED-2C-8G"
  tags               = ["purpose=module-test"]

  admin_user          = { name = "it_admin" }
  admin_user_password = var.admin_user_password

  public_endpoint = true
}
