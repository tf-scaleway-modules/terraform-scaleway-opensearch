# Complete example: private network, three nodes, faster volume, tags, named
# admin user. The deployment API is private; Dashboards stays public (see README).

variable "admin_user_password" {
  description = "Password of the admin user (12+ characters with upper, lower, digit and special). Set TF_VAR_admin_user_password; it lands in the state, so use an encrypted backend."
  type        = string
  sensitive   = true
}

variable "name_prefix" {
  description = "Prefix of the names of every resource of the example."
  type        = string
  default     = "example-opensearch"
}

variable "node_type" {
  description = "Node type (scw searchdb node-types list)."
  type        = string
  default     = "SEARCHDB-DEDICATED2-2C-8G"
}

variable "node_count" {
  description = "Number of nodes (3 for high availability)."
  type        = number
  default     = 3
}

variable "volume" {
  description = "Volume of each node."
  type = object({
    type       = string
    size_in_gb = number
  })
  default = { type = "sbs_15k", size_in_gb = 20 }
}

variable "tags" {
  description = "Tags of the deployment and the network resources, as key=value."
  type        = list(string)
  default     = ["managed_by=terraform"]
}

resource "scaleway_vpc" "this" {
  name = "${var.name_prefix}-vpc"
  tags = var.tags
}

resource "scaleway_vpc_private_network" "this" {
  name   = "${var.name_prefix}-pn"
  vpc_id = scaleway_vpc.this.id
  tags   = var.tags
}

module "opensearch" {
  source = "../../"

  name               = "${var.name_prefix}-os"
  opensearch_version = "2.0"
  node_type          = var.node_type
  node_count         = var.node_count
  volume             = var.volume
  tags               = var.tags

  admin_user          = { name = "search_admin" }
  admin_user_password = var.admin_user_password

  # Private first: the API is only reachable on this private network.
  private_network = { pn_id = scaleway_vpc_private_network.this.id }
}
