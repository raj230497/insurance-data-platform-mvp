-- Joins policies with aggregated claims stats per policy
WITH policies AS (
    SELECT * FROM {{ ref('stg_policies') }}
),

claims_agg AS (
    SELECT
        policy_id,
        COUNT(*)                                        AS total_claims,
        SUM(claim_amount_gbp)                           AS total_claim_amount_gbp,
        SUM(settlement_amount_gbp)                      AS total_settled_amount_gbp,
        COUNTIF(is_fraud_flagged)                       AS fraud_claims_count,
        COUNTIF(is_settled)                             AS settled_claims_count,
        AVG(days_to_settle)                             AS avg_days_to_settle,
        MAX(claim_date)                                 AS last_claim_date
    FROM {{ ref('stg_claims') }}
    GROUP BY 1
)

SELECT
    p.*,
    COALESCE(c.total_claims, 0)                         AS total_claims,
    COALESCE(c.total_claim_amount_gbp, 0)               AS total_claim_amount_gbp,
    COALESCE(c.total_settled_amount_gbp, 0)             AS total_settled_amount_gbp,
    COALESCE(c.fraud_claims_count, 0)                   AS fraud_claims_count,
    COALESCE(c.settled_claims_count, 0)                 AS settled_claims_count,
    c.avg_days_to_settle,
    c.last_claim_date,

    -- Loss ratio: claims paid vs premiums received
    SAFE_DIVIDE(
        COALESCE(c.total_settled_amount_gbp, 0),
        p.annual_premium_gbp
    )                                                   AS loss_ratio,

    -- Whether this policy is profitable
    COALESCE(c.total_settled_amount_gbp, 0) < p.annual_premium_gbp
                                                        AS is_profitable

FROM policies p
LEFT JOIN claims_agg c USING (policy_id)
