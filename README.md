# Insurance Data Platform MVP

A production-style data engineering portfolio project that ingests synthetic insurance data across Motor, Home, Life, Travel and Health product lines into BigQuery, transforms it through a medallion architecture using dbt, validates data quality, and orchestrates the full pipeline with Prefect. Infrastructure is provisioned with Terraform and CI/CD is implemented with GitHub Actions.

## Problem Statement
Insurance teams depend on timely, accurate policy and claims data across all product lines for pricing, claims operations, and retention decisions. Batch extracts often arrive late, contain duplicates, and records are corrected after initial delivery. This project demonstrates a reliable pipeline that produces trusted marts, enforces data quality gates, and delivers actionable insights on customer lifetime value and retention.

## Architecture
Faker (Python)
↓
BigQuery Raw (insurance_raw)
↓
dbt Staging: clean and type raw data (insurance_staging)
↓
dbt Intermediate: joins, loss ratio, profitability (insurance_staging)
↓
dbt Marts: LTV and retention insights (insurance_marts)
↓
Prefect orchestrates end to end
GitHub Actions deploys on every push to main

## Tech Stack

| Tool | Purpose |
|------|---------|
| Python + Faker | Synthetic UK insurance data generation |
| Google BigQuery | Cloud data warehouse (Sandbox, free tier) |
| Terraform | Infrastructure as code, provisions BQ datasets |
| dbt Core | Data transformation, testing and documentation |
| Prefect | Pipeline orchestration with task retries and logging |
| GitHub Actions | CI/CD: lint, dbt compile, test and deploy |

## Data Models

### Raw Layer (`insurance_raw`)
| Table | Rows | Description |
|-------|------|-------------|
| customers | 2,000 | UK insurance customers with demographics |
| policies | 5,000 | Policies across Home, Motor, Life, Travel, Health |
| claims | 2,000 | Claims with fraud flags and settlement data |

### Staging Layer (`insurance_staging`): dbt views
| Model | Description |
|-------|-------------|
| stg_customers | Cleaned customers with age banding |
| stg_policies | Cleaned policies with tenure and cover rank |
| stg_claims | Cleaned claims with settlement ratio |

### Intermediate Layer (`insurance_staging`): dbt tables
| Model | Description |
|-------|-------------|
| int_policy_claims_joined | Policies joined with aggregated claims, loss ratio and profitability flag |

### Marts Layer (`insurance_marts`): dbt tables
| Model | Description |
|-------|-------------|
| mart_customer_ltv | Lifetime value per customer with High/Mid/Low/Unprofitable segmentation |
| mart_retention | Monthly cohort retention rates for year 1, 2 and 3 |

## Key Business Metrics
- **Customer LTV**: lifetime premiums minus total settled claims per customer
- **Loss Ratio**: claims paid out vs premiums earned (Life: 12.18, Motor: 8.22)
- **LTV Segments**: High Value (>£3,000), Mid Value (>£1,000), Low Value, Unprofitable
- **Cohort Retention**: year 1 retention ~96%, declining to ~85% by year 3

## Data Quality
dbt tests enforced on every pipeline run:
- Uniqueness checks on all primary keys
- Not null checks on critical fields
- Referential integrity: every claim links to a valid policy
- Accepted values: product type, gender, credit score band

## Repo Structure
├── data/               Synthetic raw CSVs
├── ingestion/          Faker data generation and BigQuery load scripts
├── orchestration/      Prefect pipeline flow
├── transformations/    dbt project
│   └── insurance_dbt/
│       └── models/
│           ├── staging/
│           ├── intermediate/
│           └── marts/
├── infra/
│   └── terraform/      BigQuery dataset provisioning
├── .github/
│   └── workflows/      GitHub Actions CI/CD
└── docs/               Diagrams and screenshots

## How to Run

### 1. Set up environment
```bash
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
```

### 2. Add credentials

Create a service account with **least privilege**. It only needs to read and
write the three project datasets, not administer the project:

```bash
PROJECT_ID=your-project-id
SA=dbt-prefect-sa@$PROJECT_ID.iam.gserviceaccount.com

gcloud iam service-accounts create dbt-prefect-sa \
  --project "$PROJECT_ID" --display-name "dbt + Prefect pipeline"

# Submit query jobs (project level, there is no dataset-scoped equivalent)
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member "serviceAccount:$SA" --role roles/bigquery.jobUser

# Read/write data in only the three datasets this project owns
for DS in insurance_raw insurance_staging insurance_marts; do
  bq add-iam-policy-binding \
    --member "serviceAccount:$SA" \
    --role roles/bigquery.dataEditor \
    "$PROJECT_ID:$DS"
done
```

> Do **not** grant `roles/bigquery.admin`. That lets the key delete every
> dataset in the project, and the same key is used by CI.

Then authenticate locally. Prefer keyless:

```bash
gcloud auth application-default login
```

If you must use a key file, download it to the project root as
`credentials.json`. It is gitignored, and Terraform and dbt both pick it up
via `GOOGLE_APPLICATION_CREDENTIALS`. Rotate it periodically.

### 3. Environment variables

Copy `.env.example` to `.env` and fill it in. `.env` is gitignored; never
commit the real file.

```bash
cp .env.example .env
```

```
GCP_PROJECT_ID=your-project-id
GCP_REGION=europe-west2
BQ_DATASET_RAW=insurance_raw
BQ_DATASET_STAGING=insurance_staging
BQ_DATASET_MARTS=insurance_marts
GOOGLE_APPLICATION_CREDENTIALS=./credentials.json
```

### 4. Provision infrastructure
```bash
cd infra/terraform
terraform init
terraform apply
```

### 5. Run the full pipeline
```bash
python orchestration/pipeline_flow.py
```

### 6. View dbt documentation
```bash
cd transformations/insurance_dbt
dbt docs generate
dbt docs serve
```

## CI/CD Pipeline

**On a pull request:**
1. **Lint**: flake8 checks Python code quality
2. **dbt compile**: validates every model, ref, source and macro against
   BigQuery. Writes nothing.

**On a push to `main`:**
1. **Lint**
2. **Deploy**: generates and loads synthetic raw data, then runs the full dbt
   pipeline into the production BigQuery datasets

The deploy job runs `ingestion/generate_data.py` before dbt. The staging models
read from `insurance_raw`, so those source tables have to exist before any dbt
run. This keeps the pipeline reproducible from an empty project. The data is
synthetic and loaded with `WRITE_TRUNCATE`, so each deploy replaces it.

Pull requests deliberately do not materialize models. Running `dbt run` on an
unreviewed PR would execute whatever SQL is in the diff against production
data, so PRs are read-only by design. See "Isolating CI" below to get full
`dbt run` / `dbt test` coverage on PRs safely.
## Security

This is a public repository. No credential has ever been committed. `.env`
and `credentials.json` are gitignored and have never appeared in history.
The practices below keep it that way.

### Keyless CI with Workload Identity Federation

CI currently falls back to a long-lived service-account JSON key stored as the
`GCP_SA_KEY` secret. A static key never expires and works from anywhere. The
workflow already supports keyless OIDC. Set it up once and the key can be
deleted entirely:

```bash
PROJECT_ID=your-project-id
PROJECT_NUM=$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')
REPO=raj230497/insurance-data-platform-mvp
SA=dbt-prefect-sa@$PROJECT_ID.iam.gserviceaccount.com

gcloud iam workload-identity-pools create github \
  --project "$PROJECT_ID" --location global --display-name "GitHub Actions"

gcloud iam workload-identity-pools providers create-oidc github \
  --project "$PROJECT_ID" --location global \
  --workload-identity-pool github \
  --display-name "GitHub OIDC" \
  --issuer-uri "https://token.actions.githubusercontent.com" \
  --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository" \
  --attribute-condition "assertion.repository == '$REPO'"

# Let only this repository impersonate the service account
gcloud iam service-accounts add-iam-policy-binding "$SA" \
  --project "$PROJECT_ID" \
  --role roles/iam.workloadIdentityUser \
  --member "principalSet://iam.googleapis.com/projects/$PROJECT_NUM/locations/global/workloadIdentityPools/github/attribute.repository/$REPO"

echo "projects/$PROJECT_NUM/locations/global/workloadIdentityPools/github/providers/github"
```

Then add two **repository variables** (Settings > Secrets and variables > Actions > Variables):

| Variable | Value |
| --- | --- |
| `GCP_WIF_PROVIDER` | the `projects/.../providers/github` string printed above |
| `GCP_SERVICE_ACCOUNT` | `dbt-prefect-sa@<project>.iam.gserviceaccount.com` |

The workflow switches to keyless auth as soon as `GCP_WIF_PROVIDER` is set.
Once CI is green, **delete the `GCP_SA_KEY` secret and the key itself**:

```bash
gcloud iam service-accounts keys list --iam-account "$SA"
gcloud iam service-accounts keys delete <KEY_ID> --iam-account "$SA"
```

### Isolating CI

To get full `dbt run` / `dbt test` coverage on pull requests without touching
production data, point CI at a **separate GCP project**. The dataset names stay
identical, so no model or macro changes are needed, because `generate_schema_name`
hardcodes the `insurance_` prefix, so overriding only the dataset would not
isolate the marts layer.

Create a `insurance-analytics-ci` project, grant the same least-privilege roles
there, and set the `GCP_PROJECT_ID` secret per environment.

### Remote Terraform state

State is local by default, which means no locking, no history, and `tfstate` can contain
sensitive values. To move it to a versioned GCS bucket, follow the commented
`backend "gcs"` block in `infra/terraform/main.tf`.

### Terraform destroy guard

`allow_destructive_dataset_deletes` defaults to `false`, so `terraform destroy`
fails rather than silently deleting datasets that still contain tables. Set it
to `true` only for a deliberate teardown.

### Secret scanning

Enable both in **Settings > Code security**:

- **Secret scanning**: alerts on credentials already pushed
- **Push protection**: blocks a credential *before* it lands

Both are free on public repositories. Push protection is the control that would
stop a `credentials.json` push.

As a local backstop, install the pre-commit hooks:

```bash
pip install pre-commit
pre-commit install
pre-commit run --all-files
```

### Dependency pinning

`requirements.txt` pins exact versions, so CI installs precisely what is tested
locally and no new release can drift into the job that holds GCP credentials.

Direct dependencies are pinned, but transitive ones are not hash-verified. For
full supply-chain integrity, generate a hashed lock of the complete tree and
have CI install from it with `--require-hashes`:

```bash
pip install pip-tools
pip-compile --generate-hashes --allow-unsafe --strip-extras \
  --output-file requirements.lock.txt requirements.txt
```

Generate it on Linux (or in the CI container) so the resolution matches the
runner. Not enabled by default: the prefect + dbt dependency tree is large and
a mismatched resolution will fail the build.

### Cost controls

`maximum_bytes_billed` is capped at 100 GB per query in CI, so a runaway query
cannot burn the budget. Consider a billing budget alert on the project too.

### Committed credentials, what to do

If a key is ever committed, **rotate first, scrub second**. Rewriting history
does not un-leak a key that was public for even a minute:

```bash
gcloud iam service-accounts keys delete <KEY_ID> --iam-account "$SA"
```
