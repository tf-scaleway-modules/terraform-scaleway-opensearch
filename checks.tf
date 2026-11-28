# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                              PLAN-TIME CHECKS                                ║
# ║                                                                              ║
# ║  Warnings for legal but risky configurations. They never block the plan.     ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

check "public_dashboard" {
  assert {
    # Input based, so it also fires on the create plan: Scaleway always exposes
    # Dashboards on a public URL, even with a private network.
    condition     = var.private_network == null || var.public_endpoint
    error_message = "OpenSearch Dashboards stays reachable on a public URL although the API is private; it is protected by the deployment credentials only. Set public_endpoint = true to acknowledge it."
  }
}
