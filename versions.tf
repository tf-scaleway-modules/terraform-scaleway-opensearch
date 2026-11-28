# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                              VERSION CONSTRAINTS                             ║
# ║                                                                              ║
# ║  Terraform/OpenTofu and provider version requirements.                       ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

terraform {
  required_version = ">= 1.11.0" # OpenTofu/Terraform 1.11+ (organisation floor)

  required_providers {
    scaleway = {
      source = "scaleway/scaleway"
      # 2.91.0 is the first release that reconciles the endpoints when
      # private_network is added or removed (internal/services/opensearch/endpoints.go).
      version = "~> 2.91"
    }
  }
}
