# MVP Scope Lock (2-week plan)

## In scope
- Motor insurance only
- Sources:
  - policy transactions
  - claims
- Outputs:
  - dim_policy
  - fact_claim
  - mart_daily_kpis
- Engineering signals:
  - 6 to 10 dbt tests
  - 1 incremental model (claims)
  - Prefect flow orchestrating: load, dbt run, dbt test
  - Terraform for BigQuery datasets + service account IAM
  - GitHub Actions for CI on PR and CD on main

## Out of scope (for MVP)
- Additional products (home, pet, travel)
- Streaming / Kafka-style ingestion
- Complex monitoring UI and alerting integrations
- Multi-environment setup (dev/stage/prod)
- Advanced CDC framework beyond one incremental model
