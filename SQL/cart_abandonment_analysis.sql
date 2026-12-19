
USE cart_abandonment;
GO

-- =====================================================
-- 01. DATABASE INSPECTION
-- =====================================================

-- Check total records in raw table
SELECT COUNT(*) AS total_rows
FROM dbo.cart_abandonment_raw;

-- Check column names and data types
SELECT
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'cart_abandonment_raw'
ORDER BY ORDINAL_POSITION;

-- Preview original date and timestamp formats
SELECT TOP 10
    event_date,
    event_timestamp
FROM dbo.cart_abandonment_raw;


-- =====================================================
-- 02. DATA CLEANING
-- =====================================================

-- Test date and timestamp conversions
SELECT TOP 10
    event_date AS original_date,
    TRY_CONVERT(DATE, event_date, 105) AS cleaned_date,
    event_timestamp AS original_timestamp,
    TRY_CONVERT(
        DATETIME2(6),
        REPLACE(event_timestamp, ' UTC', ''),
        121
    ) AS cleaned_timestamp
FROM dbo.cart_abandonment_raw;

-- Create cleaned event-level table
SELECT
    TRY_CONVERT(DATE, event_date, 105) AS event_date,
    TRY_CONVERT(
        DATETIME2(6),
        REPLACE(event_timestamp, ' UTC', ''),
        121
    ) AS event_timestamp,
    event_name,
    user_pseudo_id,
    session_id,
    device_category,
    page_location,
    item_category,
    transaction_id
INTO dbo.cart_abandonment_clean
FROM dbo.cart_abandonment_raw;

-- Verify cleaned table
SELECT COUNT(*) AS total_rows
FROM dbo.cart_abandonment_clean;

SELECT TOP 10 *
FROM dbo.cart_abandonment_clean;


-- =====================================================
-- 03. DATA QUALITY VALIDATION
-- =====================================================

-- Check missing values
SELECT
    COUNT(*) - COUNT(event_date) AS missing_event_date,
    COUNT(*) - COUNT(event_timestamp) AS missing_event_timestamp,
    COUNT(*) - COUNT(event_name) AS missing_event_name,
    COUNT(*) - COUNT(user_pseudo_id) AS missing_user_pseudo_id,
    COUNT(*) - COUNT(session_id) AS missing_session_id,
    COUNT(*) - COUNT(device_category) AS missing_device_category,
    COUNT(*) - COUNT(page_location) AS missing_page_location,
    COUNT(*) - COUNT(item_category) AS missing_item_category,
    COUNT(*) - COUNT(transaction_id) AS missing_transaction_id
FROM dbo.cart_abandonment_clean;

-- Check exact duplicate records across all nine columns
SELECT
    COUNT(*) AS total_rows,
    COUNT(*) - COUNT(DISTINCT row_hash) AS duplicate_rows
FROM (
    SELECT
        HASHBYTES(
            'SHA2_256',
            CONCAT(
                COALESCE(CONVERT(VARCHAR(30), event_date, 23), 'NULL'), '|',
                COALESCE(CONVERT(VARCHAR(30), event_timestamp, 121), 'NULL'), '|',
                COALESCE(event_name, 'NULL'), '|',
                COALESCE(user_pseudo_id, 'NULL'), '|',
                COALESCE(CONVERT(VARCHAR(30), session_id), 'NULL'), '|',
                COALESCE(device_category, 'NULL'), '|',
                COALESCE(page_location, 'NULL'), '|',
                COALESCE(item_category, 'NULL'), '|',
                COALESCE(transaction_id, 'NULL')
            )
        ) AS row_hash
    FROM dbo.cart_abandonment_clean
) AS duplicates;

-- Check event names
SELECT DISTINCT event_name
FROM dbo.cart_abandonment_clean;

-- Check device categories
SELECT DISTINCT device_category
FROM dbo.cart_abandonment_clean;

-- Check event date range
SELECT
    MIN(event_date) AS first_event_date,
    MAX(event_date) AS last_event_date
FROM dbo.cart_abandonment_clean;

-- Check timestamp range
SELECT
    MIN(event_timestamp) AS first_timestamp,
    MAX(event_timestamp) AS last_timestamp
FROM dbo.cart_abandonment_clean;

-- Check date and timestamp consistency
SELECT COUNT(*) AS date_mismatches
FROM dbo.cart_abandonment_clean
WHERE event_date <> CAST(event_timestamp AS DATE);

-- Check missing transaction IDs by event
SELECT
    event_name,
    COUNT(*) AS total_events,
    SUM(CASE
        WHEN transaction_id IS NULL THEN 1
        ELSE 0
    END) AS missing_transaction_ids
FROM dbo.cart_abandonment_clean
GROUP BY event_name
ORDER BY event_name;

-- Check purchase rows without real transaction IDs
SELECT
    CASE
        WHEN transaction_id IS NULL THEN 'NULL'
        WHEN LTRIM(RTRIM(transaction_id)) = '' THEN 'Empty'
        WHEN LTRIM(RTRIM(transaction_id)) LIKE '(not set)%'
            THEN '(not set)'
    END AS transaction_id_status,
    COUNT(*) AS purchase_rows
FROM dbo.cart_abandonment_clean
WHERE event_name = 'purchase'
  AND (
      transaction_id IS NULL
      OR LTRIM(RTRIM(transaction_id)) = ''
      OR LTRIM(RTRIM(transaction_id)) LIKE '(not set)%'
  )
GROUP BY
    CASE
        WHEN transaction_id IS NULL THEN 'NULL'
        WHEN LTRIM(RTRIM(transaction_id)) = '' THEN 'Empty'
        WHEN LTRIM(RTRIM(transaction_id)) LIKE '(not set)%'
            THEN '(not set)'
    END;

-- Check missing product categories by event
SELECT
    event_name,
    COUNT(*) AS total_events,
    COUNT(item_category) AS events_with_category,
    COUNT(*) - COUNT(item_category) AS missing_categories
FROM dbo.cart_abandonment_clean
GROUP BY event_name
ORDER BY event_name;

-- Check blank and (not set) categories
SELECT
    COUNT(CASE WHEN item_category = '' THEN 1 END) AS blank_categories,
    COUNT(CASE WHEN item_category = '(not set)' THEN 1 END) AS not_set_categories
FROM dbo.cart_abandonment_clean;

-- Check where (not set) categories occur
SELECT
    event_name,
    COUNT(*) AS not_set_categories
FROM dbo.cart_abandonment_clean
WHERE item_category = '(not set)'
GROUP BY event_name
ORDER BY event_name;

-- Check missing page URLs
SELECT
    COUNT(CASE WHEN page_location IS NULL THEN 1 END) AS null_pages,
    COUNT(CASE WHEN page_location = '' THEN 1 END) AS blank_pages,
    COUNT(CASE WHEN page_location = '(not set)' THEN 1 END) AS not_set_pages
FROM dbo.cart_abandonment_clean;

-- Inspect checkout-related pages
SELECT
    page_location,
    event_name,
    COUNT(*) AS total_events
FROM dbo.cart_abandonment_clean
WHERE page_location LIKE '%yourinfo.html%'
   OR page_location LIKE '%payment.html%'
   OR page_location LIKE '%ordercompleted.html%'
GROUP BY page_location, event_name
ORDER BY page_location, event_name;


-- =====================================================
-- 04. SESSION KEY PREPARATION
-- =====================================================

-- Create prepared event-level table with session key
SELECT
    CONCAT(user_pseudo_id, '-', session_id) AS session_key,
    *
INTO dbo.cart_abandonment_prepared
FROM dbo.cart_abandonment_clean;

-- Verify session key creation
SELECT
    COUNT(*) AS total_rows,
    COUNT(session_key) AS rows_with_session_key,
    COUNT(DISTINCT session_key) AS unique_sessions
FROM dbo.cart_abandonment_prepared;


-- =====================================================
-- 05. SESSION-LEVEL DATA PREPARATION
-- =====================================================

-- Create one record per session with event flags, device and time
SELECT
    session_key,
    user_pseudo_id,
    session_id,
    MIN(device_category) AS device_category,
    MIN(event_timestamp) AS first_event_timestamp,
    DATEPART(HOUR, MIN(event_timestamp)) AS first_event_hour_utc,
    MAX(CASE WHEN event_name = 'view_item' THEN 1 ELSE 0 END) AS viewed_item,
    MAX(CASE WHEN event_name = 'add_to_cart' THEN 1 ELSE 0 END) AS added_to_cart,
    MAX(CASE WHEN event_name = 'begin_checkout' THEN 1 ELSE 0 END) AS began_checkout,
    MAX(CASE WHEN event_name = 'add_shipping_info' THEN 1 ELSE 0 END) AS added_shipping_info,
    MAX(CASE WHEN event_name = 'add_payment_info' THEN 1 ELSE 0 END) AS added_payment_info,
    MAX(CASE WHEN event_name = 'purchase' THEN 1 ELSE 0 END) AS completed_purchase
INTO dbo.cart_abandonment_sessions
FROM dbo.cart_abandonment_prepared
GROUP BY
    session_key,
    user_pseudo_id,
    session_id;

-- Verify session-level table
SELECT TOP 10
    session_key,
    device_category,
    first_event_timestamp,
    first_event_hour_utc
FROM dbo.cart_abandonment_sessions;

-- Check session count and uniqueness
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT session_key) AS unique_sessions
FROM dbo.cart_abandonment_sessions;

-- Check sessions with multiple device categories
SELECT COUNT(*) AS sessions_with_multiple_devices
FROM (
    SELECT session_key
    FROM dbo.cart_abandonment_prepared
    GROUP BY session_key
    HAVING COUNT(DISTINCT device_category) > 1
) AS device_check;


-- =====================================================
-- 06. OVERALL CART ABANDONMENT ANALYSIS
-- =====================================================

SELECT
    COUNT(CASE
        WHEN added_to_cart = 1 AND completed_purchase = 1
        THEN 1
    END) AS cart_sessions_with_purchase,
    COUNT(CASE
        WHEN added_to_cart = 1 AND completed_purchase = 0
        THEN 1
    END) AS abandoned_cart_sessions,
    COUNT(CASE
        WHEN added_to_cart = 1
        THEN 1
    END) AS total_cart_sessions
FROM dbo.cart_abandonment_sessions;


-- =====================================================
-- 07. CATEGORY MAPPING
-- =====================================================

-- Explore distinct raw product categories
SELECT
    item_category,
    COUNT(*) AS total_events
FROM dbo.cart_abandonment_prepared
WHERE event_name = 'add_to_cart'
  AND item_category IS NOT NULL
  AND item_category <> '(not set)'
GROUP BY item_category
ORDER BY total_events DESC;

-- Check category formats
SELECT
    CASE
        WHEN item_category LIKE '%,%' THEN 'Multiple values'
        ELSE 'Single value'
    END AS category_format,
    COUNT(*) AS total_events,
    COUNT(DISTINCT item_category) AS distinct_category_values
FROM dbo.cart_abandonment_prepared
WHERE event_name = 'add_to_cart'
  AND item_category IS NOT NULL
  AND item_category <> '(not set)'
GROUP BY
    CASE
        WHEN item_category LIKE '%,%' THEN 'Multiple values'
        ELSE 'Single value'
    END;

-- CATEGORY MAPPING
DROP TABLE IF EXISTS dbo.category_mapping;

WITH distinct_categories AS (
    SELECT DISTINCT item_category
    FROM dbo.cart_abandonment_prepared
    WHERE event_name IN ('view_item', 'add_to_cart', 'purchase')
      AND item_category IS NOT NULL
      AND item_category <> '(not set)'
),
category_parts AS (
    SELECT d.item_category, TRIM(s.value) AS category_part
    FROM distinct_categories d
    CROSS APPLY STRING_SPLIT(d.item_category, ',') s
),
clean_parts AS (
    SELECT item_category,
        CASE WHEN RIGHT(category_part, 1) = '/'
             THEN LEFT(category_part, LEN(category_part) - 1)
             ELSE category_part
        END AS category_part
    FROM category_parts
),
category_names AS (
    SELECT item_category,
        CASE
            WHEN category_part = '(not set)' THEN NULL
            WHEN category_part LIKE '%Men''s / Unisex%' THEN 'Men''s / Unisex'
            WHEN CHARINDEX('/', REVERSE(category_part)) > 0
                THEN TRIM(RIGHT(category_part,
                     CHARINDEX('/', REVERSE(category_part)) - 1))
            ELSE category_part
        END AS clean_category
    FROM clean_parts
)
SELECT DISTINCT item_category, clean_category
INTO dbo.category_mapping
FROM category_names
WHERE clean_category <> '';


-- 08. SESSION-CATEGORY TABLE
DROP TABLE IF EXISTS dbo.cart_abandonment_session_categories;

SELECT
    p.session_key,
    m.clean_category,
    MAX(CASE WHEN p.event_name = 'view_item' THEN 1 ELSE 0 END) AS viewed,
    MAX(CASE WHEN p.event_name = 'add_to_cart' THEN 1 ELSE 0 END) AS added_to_cart
INTO dbo.cart_abandonment_session_categories
FROM dbo.cart_abandonment_prepared p
INNER JOIN dbo.category_mapping m
    ON p.item_category = m.item_category
WHERE p.event_name IN ('view_item', 'add_to_cart')
  AND m.clean_category NOT IN ('Sale', 'New')
GROUP BY p.session_key, m.clean_category;


-- 09. CATEGORY CONVERSION CHECK
SELECT
    c.clean_category,
    SUM(c.viewed) AS view_sessions,
    SUM(c.added_to_cart) AS cart_sessions,
    CAST(100.0 * SUM(CASE WHEN c.viewed = 1 AND c.added_to_cart = 1
                          THEN 1 ELSE 0 END)
         / NULLIF(SUM(c.viewed), 0) AS DECIMAL(5,2)) AS add_to_cart_rate,
    SUM(CASE WHEN c.added_to_cart = 1 AND s.completed_purchase = 1
             THEN 1 ELSE 0 END) AS cart_sessions_with_purchase
FROM dbo.cart_abandonment_session_categories c
INNER JOIN dbo.cart_abandonment_sessions s
    ON c.session_key = s.session_key
GROUP BY c.clean_category
ORDER BY view_sessions DESC;

-- =====================================================
-- 10. DEVICE-WISE SHOPPING BEHAVIOUR
-- =====================================================

-- Overall device-wise session counts
SELECT
    device_category,
    COUNT(*) AS total_sessions,
    SUM(viewed_item) AS view_sessions,
    SUM(added_to_cart) AS cart_sessions,
    SUM(began_checkout) AS checkout_sessions,
    SUM(completed_purchase) AS purchased_sessions
FROM dbo.cart_abandonment_sessions
GROUP BY device_category
ORDER BY device_category;

-- Device-wise cart and checkout outcomes
SELECT
    device_category,
    SUM(added_to_cart) AS cart_sessions,
    SUM(CASE
        WHEN added_to_cart = 1 AND completed_purchase = 1
        THEN 1 ELSE 0
    END) AS cart_sessions_with_purchase,
    SUM(began_checkout) AS checkout_sessions,
    SUM(CASE
        WHEN began_checkout = 1 AND completed_purchase = 1
        THEN 1 ELSE 0
    END) AS checkout_sessions_with_purchase
FROM dbo.cart_abandonment_sessions
GROUP BY device_category
ORDER BY device_category;


-- =====================================================
-- 11. HOURLY SHOPPING ACTIVITY AND PURCHASE ANALYSIS
-- =====================================================

-- Sessions grouped by the hour the session started (UTC),matching the hour views in the Power BI dashboard
SELECT
    first_event_hour_utc,
    COUNT(*) AS total_sessions,
    SUM(viewed_item) AS view_sessions,
    SUM(added_to_cart) AS cart_sessions,
    SUM(began_checkout) AS checkout_sessions,
    SUM(completed_purchase) AS purchase_sessions,
    CAST(100.0 * SUM(CASE WHEN added_to_cart = 1 AND completed_purchase = 0
                          THEN 1 ELSE 0 END)
         / NULLIF(SUM(added_to_cart), 0) AS DECIMAL(5,2)) AS cart_abandonment_pct
FROM dbo.cart_abandonment_sessions
GROUP BY first_event_hour_utc
ORDER BY first_event_hour_utc;

-- =====================================================
-- 12. OVERALL FUNNEL ANALYSIS
-- =====================================================

-- Count unique sessions reaching each shopping stage
SELECT
    COUNT(*) AS total_sessions,
    SUM(viewed_item) AS viewed_item_sessions,
    SUM(added_to_cart) AS cart_sessions,
    SUM(began_checkout) AS checkout_sessions,
    SUM(added_shipping_info) AS shipping_sessions,
    SUM(added_payment_info) AS payment_sessions,
    SUM(completed_purchase) AS purchase_sessions
FROM dbo.cart_abandonment_sessions;


-- =====================================================
-- 13. FUNNEL EVENT SEQUENCE VALIDATION
-- =====================================================

SELECT
    COUNT(*) AS total_sessions,
    SUM(CASE
        WHEN added_to_cart = 1 AND viewed_item = 0
        THEN 1 ELSE 0
    END) AS cart_without_view,
    SUM(CASE
        WHEN began_checkout = 1 AND added_to_cart = 0
        THEN 1 ELSE 0
    END) AS checkout_without_cart,
    SUM(CASE
        WHEN added_shipping_info = 1 AND began_checkout = 0
        THEN 1 ELSE 0
    END) AS shipping_without_checkout,
    SUM(CASE
        WHEN added_payment_info = 1 AND added_shipping_info = 0
        THEN 1 ELSE 0
    END) AS payment_without_shipping,
    SUM(CASE
        WHEN completed_purchase = 1 AND added_payment_info = 0
        THEN 1 ELSE 0
    END) AS purchase_without_payment
FROM dbo.cart_abandonment_sessions;

