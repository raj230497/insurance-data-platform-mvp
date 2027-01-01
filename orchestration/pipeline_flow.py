import subprocess
import sys
from pathlib import Path

from prefect import flow, task, get_run_logger
from dotenv import load_dotenv

load_dotenv()

# Paths
PROJECT_ROOT = Path(__file__).parent.parent
DBT_DIR = PROJECT_ROOT / "transformations" / "insurance_dbt"


# Tasks
@task(name="generate-raw-data", retries=2, retry_delay_seconds=10)
def generate_data():
    logger = get_run_logger()
    logger.info("Generating synthetic insurance data")
    result = subprocess.run(
        [sys.executable, "ingestion/generate_data.py"],
        capture_output=True, text=True, cwd=PROJECT_ROOT
    )
    if result.returncode != 0:
        raise RuntimeError(f"Data generation failed:\n{result.stderr}")
    logger.info(result.stdout)


@task(name="dbt-run-staging", retries=2, retry_delay_seconds=5)
def dbt_staging():
    logger = get_run_logger()
    logger.info("Running dbt staging models")
    result = subprocess.run(
        ["dbt", "run", "--select", "staging"],
        capture_output=True, text=True, cwd=DBT_DIR
    )
    if result.returncode != 0:
        raise RuntimeError(f"dbt staging failed:\n{result.stdout}")
    logger.info(result.stdout)


@task(name="dbt-test-staging", retries=2, retry_delay_seconds=5)
def dbt_test():
    logger = get_run_logger()
    logger.info("Running dbt tests")
    result = subprocess.run(
        ["dbt", "test", "--select", "staging"],
        capture_output=True, text=True, cwd=DBT_DIR
    )
    if result.returncode != 0:
        raise RuntimeError(f"dbt tests failed:\n{result.stdout}")
    logger.info(result.stdout)


@task(name="dbt-run-marts", retries=2, retry_delay_seconds=5)
def dbt_marts():
    logger = get_run_logger()
    logger.info("Building mart models")
    result = subprocess.run(
        ["dbt", "run", "--select", "intermediate+ marts"],
        capture_output=True, text=True, cwd=DBT_DIR
    )
    if result.returncode != 0:
        raise RuntimeError(f"dbt marts failed:\n{result.stdout}")
    logger.info(result.stdout)


# Flow
@flow(
    name="insurance-analytics-pipeline",
    description="End to end pipeline: data generation, dbt staging, tests, marts",
    log_prints=True,
)
def insurance_pipeline(run_ingestion: bool = True):
    logger = get_run_logger()
    logger.info("Starting Insurance Analytics Pipeline")

    if run_ingestion:
        generate_data()

    dbt_staging()
    dbt_test()
    dbt_marts()

    logger.info("Pipeline complete!")


if __name__ == "__main__":
    insurance_pipeline()
