output "deployment_id" {
  description = "The ID of the deployment."
  value       = module.opensearch.deployment_id
}

output "public_endpoint" {
  description = "OpenSearch API host and port on the public network."
  value       = module.opensearch.public_endpoint
}
