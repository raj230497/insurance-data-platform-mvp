-- Cleans and types raw claims data
WITH source AS (
    SELECT * FROM {{ source('insurance_raw', 'claims') }}
),

renamed AS (
    SELECT
        claim_id,
        policy_id,
        DATE(claim_date)                                AS claim_date,
        claim_type,
        CAST(claim_amount_gbp AS NUMERIC)               AS claim_amount_gbp,
        CAST(settlement_amount_gbp AS NUMERIC)          AS settlement_amount_gbp,
        UPPER(status)                                   AS claim_status,
        CAST(days_to_settle AS INT64)                   AS days_to_settle,
        CAST(fraud_flag AS BOOL)                        AS is_fraud_flagged,
        TIMESTAMP(created_at)                           AS created_at,

        -- Derived fields
        SAFE_DIVIDE(
            CAST(settlement_amount_gbp AS NUMERIC),
            CAST(claim_amount_gbp AS NUMERIC)
        )                                               AS settlement_ratio,
        UPPER(status) = 'SETTLED'                       AS is_settled

    FROM source
    WHERE claim_id IS NOT NULL
      AND policy_id IS NOT NULL
)

SELECT * FROM renamed
