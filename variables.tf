# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                              INPUT VARIABLES                                 ║
# ║                                                                              ║
# ║  Configurable parameters for one Scaleway Managed OpenSearch deployment.     ║
# ║  Variables are organized by category with comprehensive validation.          ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

# ==============================================================================
# Project Configuration
# ==============================================================================

variable "project_id" {
  description = "Scaleway Project ID (UUID) in which the deployment is created. `null` uses the default project of the provider configuration; the project actually used is exposed by the `project_id` output. Changing it replaces the deployment."
  type        = string
  default     = null

  validation {
    condition     = var.project_id == null || can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.project_id))
    error_message = "project_id must be a valid UUID (lowercase hexadecimal)."
  }
}

variable "region" {
  description = "Scaleway region in which the deployment is created (for example `fr-par`). `null` uses the region of the provider configuration. Changing it replaces the deployment."
  type        = string
  default     = null

  validation {
    condition     = var.region == null || can(regex("^[a-z]{2}-[a-z]{3}$", var.region))
    error_message = "region must look like fr-par."
  }
}

# ==============================================================================
# Deployment Configuration
# ==============================================================================

variable "name" {
  description = "Name of the deployment. 1 to 63 characters: lowercase letters, digits and hyphens, starting with a letter. Changed in place."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,62}$", var.name))
    error_message = "name must be 1-63 characters: lowercase letters, digits and hyphens, starting with a letter."
  }
}

variable "opensearch_version" {
  description = "OpenSearch version as `major.minor`, for example `2.0`. List the versions offered with `scw searchdb versions list`. Changing it replaces the deployment (data loss)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+$", var.opensearch_version))
    error_message = "opensearch_version must be numeric major.minor, for example 2.0."
  }
}

variable "node_type" {
  description = "Node type, which sets CPU and RAM, for example `SEARCHDB-SHARED-2C-8G` or `SEARCHDB-DEDICATED2-2C-8G`. List the types offered with `scw searchdb node-types list`. Changing it replaces the deployment (data loss)."
  type        = string

  validation {
    condition     = length(var.node_type) > 0
    error_message = "node_type must not be empty."
  }
}

variable "node_count" {
  description = "Number of nodes. Changing it scales the deployment in place, without recreation or data loss."
  type        = number
  default     = 1

  validation {
    condition     = var.node_count >= 1 && floor(var.node_count) == var.node_count
    error_message = "node_count must be an integer >= 1."
  }
}

variable "volume" {
  description = "Volume of each node: `type` is `sbs_5k` or `sbs_15k` (IOPS class) and `size_in_gb` its size in GB. Changing either replaces the deployment (data loss)."
  type = object({
    type       = optional(string, "sbs_5k")
    size_in_gb = optional(number, 5)
  })
  default = { type = "sbs_5k", size_in_gb = 5 }

  validation {
    condition     = contains(["sbs_5k", "sbs_15k"], var.volume.type)
    error_message = "volume.type must be sbs_5k or sbs_15k."
  }

  validation {
    condition     = var.volume.size_in_gb > 0 && floor(var.volume.size_in_gb) == var.volume.size_in_gb
    error_message = "volume.size_in_gb must be a positive integer."
  }
}

variable "tags" {
  description = "Tags applied to the deployment, as `key=value` strings without spaces. Changed in place."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for tag in var.tags : can(regex("^[^=[:space:]]+=[^[:space:]]*$", tag))])
    error_message = "tags must be key=value strings without spaces."
  }
}

# ==============================================================================
# Admin User
# ==============================================================================

variable "admin_user" {
  description = "Admin user of the deployment: `name` is its user name. `null`, or a `null` name, uses the default user name of the provider. Changing the name replaces the deployment (data loss)."
  type = object({
    name = optional(string)
  })
  default = null

  validation {
    condition     = var.admin_user == null || var.admin_user.name == null || can(regex("^[A-Za-z][A-Za-z0-9_-]{0,62}$", var.admin_user.name))
    error_message = "admin_user.name must start with a letter and contain only letters, digits, _ and - (1-63 characters)."
  }
}

variable "admin_user_password" {
  description = "Password of the admin user, used only when the deployment is created (later changes are ignored, see the README for the rotation path). At least 12 characters with an uppercase letter, a lowercase letter, a digit and a special character. DEVIATION(terraform-security): the provider has no write-only argument for it, so it lands in the state: use an encrypted remote backend. Provide it with `TF_VAR_admin_user_password`, never in a committed file."
  type        = string
  sensitive   = true
  # DEVIATION(terraform-security): not ephemeral, scaleway_opensearch_deployment has no password_wo.

  validation {
    condition     = length(var.admin_user_password) >= 12
    error_message = "admin_user_password must be at least 12 characters long."
  }

  validation {
    condition = alltrue([
      can(regex("[A-Z]", var.admin_user_password)),
      can(regex("[a-z]", var.admin_user_password)),
      can(regex("[0-9]", var.admin_user_password)),
      can(regex("[^A-Za-z0-9]", var.admin_user_password)),
    ])
    error_message = "admin_user_password must contain an uppercase letter, a lowercase letter, a digit and a special character."
  }
}

# ==============================================================================
# Network Access
# ==============================================================================

variable "private_network" {
  description = "Private network of the deployment: `pn_id` is the private network ID (`<uuid>` or `<region>/<uuid>`) the OpenSearch API is exposed on. `null` keeps the API on a public endpoint, which requires `public_endpoint = true`. Added or removed in place."
  type = object({
    pn_id = string
  })
  default = null

  validation {
    condition     = var.private_network == null || can(regex("^([a-z]{2}-[a-z]{3}(-[0-9]+)?/)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.private_network.pn_id))
    error_message = "private_network.pn_id must be a UUID, optionally prefixed by the region (fr-par/<uuid>)."
  }
}

variable "public_endpoint" {
  description = "Acknowledges that the deployment is reachable on a public endpoint. Required (`true`) when `private_network` is null; with a private network it only silences the `public_dashboard` check, because Scaleway keeps OpenSearch Dashboards on a public URL. It changes no argument of the deployment."
  type        = bool
  default     = false
}
