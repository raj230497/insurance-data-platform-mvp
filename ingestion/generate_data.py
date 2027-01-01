import os
import random
from datetime import datetime, timedelta

import pandas as pd
from dotenv import load_dotenv
from faker import Faker
from google.cloud import bigquery

# Setup
load_dotenv()
fake = Faker("en_GB")
random.seed(42)

PROJECT_ID   = os.getenv("GCP_PROJECT_ID")
DATASET_RAW  = os.getenv("BQ_DATASET_RAW")

N_CUSTOMERS = 2000
N_POLICIES  = 5000
N_CLAIMS    = 2000


# Generators
def generate_customers(n: int) -> pd.DataFrame:
    rows = []
    for i in range(n):
        rows.append({
            "customer_id":          f"CUST-{i+1:05d}",
            "age":                  random.randint(18, 85),
            "gender":               random.choice(["M", "F", "Non-binary"]),
            "postcode_district":    fake.postcode().split(" ")[0],
            "credit_score_band":    random.choice(["Poor", "Fair", "Good", "Excellent"]),
            "is_ncd_holder":        random.random() > 0.4,
            "acquisition_channel":  random.choice(["Direct", "Broker", "Online", "Comparison"]),
            "created_at":           fake.date_time_between(
                                        start_date="-4y", end_date="now"
                                    ).isoformat(),
        })
    return pd.DataFrame(rows)


def generate_policies(n: int) -> pd.DataFrame:
    rows = []
    for i in range(n):
        start        = fake.date_between(start_date="-3y", end_date="today")
        tenure_days  = random.randint(30, 1095)
        end          = start + timedelta(days=tenure_days)
        rows.append({
            "policy_id":            f"POL-{i+1:05d}",
            "customer_id":          f"CUST-{random.randint(1, 2000):05d}",
            "product_type":         random.choice(["Home", "Motor", "Life", "Travel", "Health"]),
            "cover_level":          random.choice(["Basic", "Standard", "Premium"]),
            "annual_premium_gbp":   round(random.uniform(150, 2500), 2),
            "policy_start_date":    start.isoformat(),
            "policy_end_date":      end.isoformat(),
            "is_active":            end >= datetime.today().date(),
            "renewal_count":        random.randint(0, 5),
            "channel":              random.choice(["Direct", "Broker", "Online", "Comparison"]),
            "region":               fake.county(),
            "created_at":           fake.date_time_between(
                                        start_date="-3y", end_date="now"
                                    ).isoformat(),
        })
    return pd.DataFrame(rows)


def generate_claims(n: int, policy_ids: list) -> pd.DataFrame:
    rows = []
    for i in range(n):
        rows.append({
            "claim_id":               f"CLM-{i+1:05d}",
            "policy_id":              random.choice(policy_ids),
            "claim_date":             fake.date_between(
                                          start_date="-2y", end_date="today"
                                      ).isoformat(),
            "claim_type":             random.choice([
                                          "Theft", "Accident", "Flood",
                                          "Fire", "Liability", "Medical"
                                      ]),
            "claim_amount_gbp":       round(random.uniform(100, 50000), 2),
            "settlement_amount_gbp":  round(random.uniform(50, 45000), 2),
            "status":                 random.choice([
                                          "Settled", "Pending",
                                          "Rejected", "Under Review"
                                      ]),
            "days_to_settle":         random.randint(1, 180) if random.random() > 0.2 else None,
            "fraud_flag":             random.random() < 0.03,
            "created_at":             fake.date_time_between(
                                          start_date="-2y", end_date="now"
                                      ).isoformat(),
        })
    return pd.DataFrame(rows)


# BigQuery Upload
def upload_to_bq(df: pd.DataFrame, table: str):
    client    = bigquery.Client(project=PROJECT_ID)
    table_ref = f"{PROJECT_ID}.{DATASET_RAW}.{table}"
    job_config = bigquery.LoadJobConfig(write_disposition="WRITE_TRUNCATE")
    job = client.load_table_from_dataframe(df, table_ref, job_config=job_config)
    job.result()
    print(f"Loaded {len(df):,} rows  to  {table_ref}")


# Main
if __name__ == "__main__":
    print("Generating synthetic insurance data\n")

    customers_df = generate_customers(N_CUSTOMERS)
    policies_df  = generate_policies(N_POLICIES)
    claims_df    = generate_claims(N_CLAIMS, policies_df["policy_id"].tolist())

    # Save locally
    os.makedirs("data/raw", exist_ok=True)
    customers_df.to_csv("data/raw/customers.csv", index=False)
    policies_df.to_csv("data/raw/policies.csv",   index=False)
    claims_df.to_csv("data/raw/claims.csv",        index=False)
    print("CSVs saved to data/raw/\n")

    # Upload to BigQuery
    upload_to_bq(customers_df, "customers")
    upload_to_bq(policies_df,  "policies")
    upload_to_bq(claims_df,    "claims")

    print("\n All tables loaded to BigQuery!")
