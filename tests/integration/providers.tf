# Credentials and project come from SCW_ACCESS_KEY, SCW_SECRET_KEY and
# SCW_DEFAULT_PROJECT_ID in the environment; run.sh sets the region.
provider "scaleway" {
  region = "fr-par"
}
