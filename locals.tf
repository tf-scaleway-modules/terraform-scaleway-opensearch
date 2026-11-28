# ╔══════════════════════════════════════════════════════════════════════════════╗
# ║                              LOCAL VALUES                                    ║
# ║                                                                              ║
# ║  Endpoint objects derived from the endpoints returned by the API.            ║
# ╚══════════════════════════════════════════════════════════════════════════════╝

locals {
  # OpenSearch API services of every endpoint ("api" historically, "api-opensearch" now)
  api_services = flatten([
    for endpoint in scaleway_opensearch_deployment.this.endpoints : [
      for service in endpoint.services : {
        public = endpoint.public
        host   = service.url
        port   = service.port
      } if contains(["api", "api-opensearch"], service.name)
    ]
  ])

  private_api = [for service in local.api_services : { host = service.host, port = service.port } if !service.public]
  public_api  = [for service in local.api_services : { host = service.host, port = service.port } if service.public]
}
