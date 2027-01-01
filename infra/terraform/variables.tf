variable "project_id" {
  type        = string
  description = "GCP project id"
}

variable "region" {
  type        = string
  description = "Default region (e.g. europe-west2)"
  default     = "europe-west2"
}

variable "credentials_file" {
  type        = string
  description = <<-EOT
    Optional path to a service-account key file. Leave null to use Application
    Default Credentials, which is the recommended path. Never commit the key
    file itself, or a tfvars file containing this path.
  EOT
  default     = null
  sensitive   = true
}

variable "allow_destructive_dataset_deletes" {
  type        = bool
  description = <<-EOT
    When true, `terraform destroy` deletes BigQuery datasets even if they still
    contain tables. Defaults to false so a stray destroy cannot wipe the
    warehouse. Set to true only for a deliberate teardown.
  EOT
  default     = false
}
