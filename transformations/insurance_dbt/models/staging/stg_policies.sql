-- Cleans and types raw policy data
WITH source AS (
    SELECT * FROM {{ source('insurance_raw', 'policies') }}
),

renamed AS (
    SELECT
        policy_id,
        customer_id,
        UPPER(product_type)                             AS product_type,
        UPPER(cover_level)                              AS cover_level,
        CAST(annual_premium_gbp AS NUMERIC)             AS annual_premium_gbp,
        DATE(policy_start_date)                         AS policy_start_date,
        DATE(policy_end_date)                           AS policy_end_date,
        CAST(is_active AS BOOL)                         AS is_active,
        COALESCE(renewal_count, 0)                      AS renewal_count,
        channel,
        region,
        TIMESTAMP(created_at)                           AS created_at,

        -- Derived fields
        DATE_DIFF(
            DATE(policy_end_date),
            DATE(policy_start_date),
            DAY
        )                                               AS policy_tenure_days,
        renewal_count > 0                               AS is_renewal,
        CASE
            WHEN UPPER(cover_level) = 'PREMIUM'  THEN 3
            WHEN UPPER(cover_level) = 'STANDARD' THEN 2
            ELSE 1
        END                                             AS cover_level_rank

    FROM source
    WHERE policy_id IS NOT NULL
)

SELECT * FROM renamed
