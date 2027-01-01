-- Cleans and types raw customer data
WITH source AS (
    SELECT * FROM {{ source('insurance_raw', 'customers') }}
),

renamed AS (
    SELECT
        customer_id,
        age,
        gender,
        postcode_district,
        CAST(is_ncd_holder AS BOOL)                     AS is_ncd_holder,
        credit_score_band,
        acquisition_channel,
        TIMESTAMP(created_at)                           AS created_at,

        -- Age banding for cohort analysis
        CASE
            WHEN age < 25 THEN '18-24'
            WHEN age < 35 THEN '25-34'
            WHEN age < 50 THEN '35-49'
            WHEN age < 65 THEN '50-64'
            ELSE '65+'
        END                                             AS age_band

    FROM source
    WHERE customer_id IS NOT NULL
)

SELECT * FROM renamed
