-- Monthly retention cohort analysis
WITH policies AS (
    SELECT
        customer_id,
        policy_start_date,
        policy_end_date,
        is_active,
        annual_premium_gbp,
        renewal_count,
        product_type
    FROM {{ ref('stg_policies') }}
),

monthly_cohorts AS (
    SELECT
        DATE_TRUNC(policy_start_date, MONTH)            AS cohort_month,
        customer_id,
        MIN(policy_start_date)                          AS first_policy_date
    FROM policies
    GROUP BY 1, 2
),

retention AS (
    SELECT
        mc.cohort_month,
        COUNT(DISTINCT mc.customer_id)                  AS cohort_size,
        COUNT(DISTINCT CASE
            WHEN p.renewal_count >= 1 THEN p.customer_id
        END)                                            AS retained_yr1,
        COUNT(DISTINCT CASE
            WHEN p.renewal_count >= 2 THEN p.customer_id
        END)                                            AS retained_yr2,
        COUNT(DISTINCT CASE
            WHEN p.renewal_count >= 3 THEN p.customer_id
        END)                                            AS retained_yr3,
        AVG(p.annual_premium_gbp)                       AS avg_premium,
        SUM(p.annual_premium_gbp)                       AS total_cohort_premium
    FROM monthly_cohorts mc
    JOIN policies p USING (customer_id)
    GROUP BY 1
)

SELECT
    cohort_month,
    cohort_size,
    retained_yr1,
    retained_yr2,
    retained_yr3,
    ROUND(SAFE_DIVIDE(retained_yr1, cohort_size), 3)    AS retention_rate_yr1,
    ROUND(SAFE_DIVIDE(retained_yr2, cohort_size), 3)    AS retention_rate_yr2,
    ROUND(SAFE_DIVIDE(retained_yr3, cohort_size), 3)    AS retention_rate_yr3,
    ROUND(avg_premium, 2)                               AS avg_premium_gbp,
    ROUND(total_cohort_premium, 2)                      AS total_cohort_premium_gbp
FROM retention
ORDER BY cohort_month
