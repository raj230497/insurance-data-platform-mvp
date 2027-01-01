terraform {
  required_version = ">= 1.5.0"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.0"
    }
  }

  # Remote state
  # State is local by default, which means no locking, no history, and a
  # tfstate file on one machine that can contain sensitive values.
  #
  # To move to versioned, locking remote state:
  #   1. gsutil mb -p <project> -l europe-west2 gs://<project>-tfstate
  #   2. gsutil versioning set on gs://<project>-tfstate
  #   3. Uncomment the block below, set the bucket name
  #   4. terraform init -migrate-state
  #
  # backend "gcs" {
  #   bucket = "insurance-analytics-mvp-tfstate"
  #   prefix = "infra/terraform/state"
  # }
}

provider "google" {
  project = var.project_id
  region  = var.region

  # No credentials are hardcoded here. By default the provider uses
  # Application Default Credentials, resolved from, in order:
  #   - the GOOGLE_APPLICATION_CREDENTIALS environment variable
  #   - `gcloud auth application-default login`
  #   - the attached service account, when running on GCP
  #
  # Set `credentials_file` only if you must point at a specific key file, and
  # keep that path out of version control (see terraform.tfvars.example).
  credentials = var.credentials_file != null ? file(var.credentials_file) : null
}

# Raw: landing zone for ingested data
resource "google_bigquery_dataset" "raw" {
  dataset_id    = "insurance_raw"
  friendly_name = "Insurance Raw"
  description   = "Landing zone for raw policy and claims data"
  location      = var.region

  # Guard rail: `terraform destroy` will fail rather than silently delete the
  # tables in this dataset. Set to true deliberately, for a one-off teardown.
  delete_contents_on_destroy = var.allow_destructive_dataset_deletes
}

# Staging: cleaned and typed data
resource "google_bigquery_dataset" "staging" {
  dataset_id    = "insurance_staging"
  friendly_name = "Insurance Staging"
  description   = "Cleaned and typed data from dbt staging models"
  location      = var.region

  delete_contents_on_destroy = var.allow_destructive_dataset_deletes
}

# Marts: final business metrics
resource "google_bigquery_dataset" "marts" {
  dataset_id    = "insurance_marts"
  friendly_name = "Insurance Marts"
  description   = "LTV, retention and claims marts"
  location      = var.region

  delete_contents_on_destroy = var.allow_destructive_dataset_deletes
}
