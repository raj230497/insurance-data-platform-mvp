-- Customer Lifetime Value model
WITH customer_policies AS (
    SELECT
        p.customer_id,
        COUNT(DISTINCT p.policy_id)                     AS total_policies,
        SUM(p.annual_premium_gbp)                       AS total_premiums_gbp,
        SUM(p.total_claim_amount_gbp)                   AS total_claims_gbp,
        SUM(p.total_settled_amount_gbp)                 AS total_settled_gbp,
        MAX(p.renewal_count)                            AS max_renewals,
        COUNTIF(p.is_active)                            AS active_policy_count,
        MIN(p.policy_start_date)                        AS first_policy_date,
        MAX(p.policy_end_date)                          AS last_policy_date,
        SUM(p.total_claims)                             AS lifetime_claim_count
    FROM {{ ref('int_policy_claims_joined') }} p
    GROUP BY 1
),

customers AS (
    SELECT * FROM {{ ref('stg_customers') }}
),

final AS (
    SELECT
        c.customer_id,
        c.age,
        c.age_band,
        c.gender,
        c.postcode_district,
        c.credit_score_band,
        c.is_ncd_holder,
        c.acquisition_channel,
        c.created_at                                    AS customer_since,

        -- Volume
        cp.total_policies,
        cp.active_policy_count,
        cp.max_renewals,

        -- Financials
        ROUND(cp.total_premiums_gbp, 2)                 AS lifetime_premiums_gbp,
        ROUND(cp.total_claims_gbp, 2)                   AS lifetime_claims_gbp,
        ROUND(cp.total_settled_gbp, 2)                  AS lifetime_settled_gbp,
  ROUND(COALESCE(cp.total_premiums_gbp, 0) - COALESCE(cp.total_settled_gbp, 0), 2)
                                                        AS customer_ltv_gbp,

        -- LTV Segment
        CASE
            WHEN (cp.total_premiums_gbp - cp.total_settled_gbp) > 3000 THEN 'High Value'
            WHEN (cp.total_premiums_gbp - cp.total_settled_gbp) > 1000 THEN 'Mid Value'
            WHEN (cp.total_premiums_gbp - cp.total_settled_gbp) > 0    THEN 'Low Value'
            ELSE 'Unprofitable'
        END                                             AS ltv_segment,

        -- Tenure
        DATE_DIFF(cp.last_policy_date, cp.first_policy_date, MONTH)
                                                        AS tenure_months,

        -- Engagement
        cp.lifetime_claim_count,

        -- Churn risk proxy
        cp.active_policy_count = 0                      AS is_churned

    FROM customers c
    LEFT JOIN customer_policies cp USING (customer_id)
)

SELECT * FROM final
