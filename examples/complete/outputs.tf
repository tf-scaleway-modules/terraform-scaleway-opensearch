output "deployment_id" {
  description = "The ID of the deployment."
  value       = module.opensearch.deployment_id
}

output "private_endpoint" {
  description = "OpenSearch API host and port on the private network."
  value       = module.opensearch.private_endpoint
}

output "dashboard_host" {
  description = "Public host name of OpenSearch Dashboards (stays public with a private network)."
  value       = module.opensearch.dashboard_host
}
