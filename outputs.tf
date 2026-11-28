# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                              MODULE OUTPUTS                                  ║
# ║                                                                              ║
# ║  Identity and endpoints of the OpenSearch deployment.                        ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

output "project_id" {
  description = "The ID of the Scaleway project of the deployment (the provider default project when the project_id input is null)."
  value       = scaleway_opensearch_deployment.this.project_id
}

output "deployment_id" {
  description = "The ID of the deployment in the format `{region}/{id}`."
  value       = scaleway_opensearch_deployment.this.id
}

output "deployment_region" {
  description = "The region where the deployment is created."
  value       = scaleway_opensearch_deployment.this.region
}

output "private_endpoint" {
  description = "OpenSearch API on the private network as `{ host, port }` (`host` is the bare host name returned by the API, without scheme), null when the deployment has none."
  value       = try(local.private_api[0], null)
}

output "public_endpoint" {
  description = "OpenSearch API on the public network as `{ host, port }` (`host` is the bare host name returned by the API, without scheme), null when the deployment has none."
  value       = try(local.public_api[0], null)
}

output "dashboard_host" {
  description = "Public host name of OpenSearch Dashboards (no scheme, port 5601 over https), null when there is none. It stays public even with a private network."
  value       = try(scaleway_opensearch_deployment.this.public_dashboard_url, "") != "" ? scaleway_opensearch_deployment.this.public_dashboard_url : null
}
