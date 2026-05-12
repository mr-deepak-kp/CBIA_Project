-- ============================================================
-- PROJECT  : CBIA - Customer Behavior Intelligence & Analytics
-- AUTHOR   : Deepak Kumar Prasad
-- DATABASE : MySQL
-- FILE     : 06_SQL_Scripts_MySQL.sql
-- ============================================================

-- Create & Use Database
CREATE DATABASE IF NOT EXISTS customer_behavior;
USE customer_behavior;

-- ============================================================
-- PURPOSE  : Analytics layer for Power BI Dashboard
-- INPUT    : customer_data table (imported from customer_cleaned.csv)
-- ============================================================

-- ============================================================
-- SCRIPT 1 — TABLE CREATION & DATA LOADing 
-- ============================================================


drop table if exists customer_data;

-- Step 1: Creating main table

CREATE TABLE IF NOT EXISTS customer_data (
    Customer_ID             INT,
    Age                     INT,
    Age_Group               VARCHAR(20),
    Gender                  VARCHAR(15),
    Location                VARCHAR(50),
    Order_ID                VARCHAR(20),
    Order_Date              DATE,
    Item_Purchased          VARCHAR(100),
    Category                VARCHAR(60),
    Quantity                INT,
    Purchase_Amount_USD     DECIMAL(10,2),
    Discount_Applied        VARCHAR(10),
    Revenue                 DECIMAL(10,2),
    Payment_Method          VARCHAR(40),
    Shipping_Type           VARCHAR(30),
    Season                  VARCHAR(20),
    Review_Rating           DECIMAL(3,1),
    Subscription_Status     VARCHAR(10),
    Previous_Purchases      INT,
    Frequency_of_Purchases  VARCHAR(50),
    Size                    VARCHAR(10),
    Color                   VARCHAR(30)
);

-- Step 2: Load CSV file 
-- Select file : customer_cleaned.csv
-- Table: customer_data

-- conform 
SELECT count(*)
FROM customer_data;

SELECT *
FROM customer_data
LIMIT 20;

-- checking blank cell 
SELECT count(*) as count_total  FROM customer_data 
WHERE Age_Group IS NULL OR Age_Group = '';

-- How many blank ? 
SELECT 
    COUNT(*) AS total_rows,
    SUM(CASE WHEN Age_Group IS NULL OR Age_Group = '' THEN 1 ELSE 0 END) AS blank_age_group,
    MIN(Age) AS min_age,
    MAX(Age) AS max_age
FROM customer_data
WHERE Age_Group IS NULL OR Age_Group = '';

-- Safe mode off
SET SQL_SAFE_UPDATES = 0;

-- update column 
UPDATE customer_data
SET Age_Group = CASE
    WHEN Age BETWEEN 18 AND 25 THEN '18-25'
    WHEN Age BETWEEN 26 AND 35 THEN '26-35'
    WHEN Age BETWEEN 36 AND 45 THEN '36-45'
    WHEN Age BETWEEN 46 AND 55 THEN '46-55'
    WHEN Age BETWEEN 56 AND 70 THEN '56-70'
    ELSE '70+'
END
WHERE Age_Group IS NULL OR Age_Group = '';

-- Safe mode wapas on karo
SET SQL_SAFE_UPDATES = 1;

-- Verify
SELECT Age_Group, COUNT(*) AS count
FROM customer_data
GROUP BY Age_Group
ORDER BY Age_Group;



-- Step 3: Quick data validation
SELECT
    COUNT(*)                          AS total_rows,
    COUNT(DISTINCT Customer_ID)       AS unique_customers,
    COUNT(DISTINCT Category)          AS categories,
    MIN(Order_Date)                   AS date_from,
    MAX(Order_Date)                   AS date_to,
    ROUND(SUM(Revenue), 2)            AS total_revenue,
    ROUND(AVG(Revenue), 2)            AS avg_revenue
FROM customer_data;


-- ============================================================
-- SCRIPT 2 — REVENUE ANALYTICS
-- ============================================================

-- 2.1 Total Revenue by Category
SELECT
    Category,
    COUNT(*)                            AS orders,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_revenue,
    ROUND(SUM(Revenue) * 100.0 /
        SUM(SUM(Revenue)) OVER (), 1)   AS revenue_share_pct
FROM customer_data
GROUP BY Category
ORDER BY total_revenue DESC;

-- 2.2 Monthly Revenue Trend
SELECT
    DATE_FORMAT(Order_Date, '%Y-%m')       AS year_months,
    COUNT(*)                            AS orders,
    COUNT(DISTINCT Customer_ID)         AS active_customers,
    ROUND(SUM(Revenue), 2)              AS monthly_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_order_value
FROM customer_data
GROUP BY year_months
ORDER BY year_months;

-- 2.3 Revenue by Season
SELECT
    Season,
    COUNT(*)                            AS orders,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_order_value,
    ROUND(SUM(Revenue) * 100.0 /
        SUM(SUM(Revenue)) OVER (), 1)   AS revenue_share_pct
FROM customer_data
GROUP BY Season
ORDER BY total_revenue DESC;

-- 2.4 Top 10 Customers by Revenue
SELECT
    Customer_ID,
    Age,
    Gender,
    Location,
    Category,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    COUNT(*)                            AS orders,
    ROUND(AVG(Review_Rating), 2)        AS avg_rating
FROM customer_data
GROUP BY Customer_ID, Age, Gender, Location, Category
ORDER BY total_revenue DESC
LIMIT 10;

-- 2.5 Revenue by Location (Top 10 States)
SELECT
    Location,
    COUNT(DISTINCT Customer_ID)         AS customers,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_revenue_per_order
FROM customer_data
GROUP BY Location
ORDER BY total_revenue DESC
LIMIT 10;

-- 2.6 Average Order Value (AOV) by Payment Method
SELECT
    Payment_Method,
    COUNT(*)                            AS transactions,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_order_value
FROM customer_data
GROUP BY Payment_Method
ORDER BY avg_order_value DESC;

-- 2.7 Revenue by Shipping Type
SELECT
    Shipping_Type,
    COUNT(*)                            AS orders,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_order_value,
    ROUND(AVG(Review_Rating), 2)        AS avg_rating
FROM customer_data
GROUP BY Shipping_Type
ORDER BY total_revenue DESC;

-- 2.8 Discount Impact on Revenue
SELECT
    Discount_Applied,
    COUNT(*)                            AS orders,
    ROUND(SUM(Revenue), 2)              AS total_revenue,
    ROUND(AVG(Revenue), 2)              AS avg_order_value,
    ROUND(AVG(Review_Rating), 2)        AS avg_rating
FROM customer_data
GROUP BY Discount_Applied;


-- ============================================================
-- SCRIPT 3 — RFM SQL LAYER (Window Functions)
-- ============================================================

-- 3.1 Calculate RFM Metrics using Window Functions
WITH rfm_base AS (
    SELECT
        Customer_ID,
        DATEDIFF('2024-12-31', MAX(Order_Date))      AS recency_days,
        MAX(Previous_Purchases)             AS frequency,
        ROUND(SUM(Revenue), 2)              AS monetary
    FROM customer_data
    GROUP BY Customer_ID
),

-- 3.2 NTILE Quintile Scoring (1-5)
rfm_scored AS (
    SELECT
        Customer_ID,
        recency_days,
        frequency,
        monetary,
        -- Recency: lower days = better = score 5
        CASE
            WHEN recency_days <= 146 THEN 5
            WHEN recency_days <= 292 THEN 4
            WHEN recency_days <= 438 THEN 3
            WHEN recency_days <= 584 THEN 2
            ELSE 1
        END AS r_score,
        -- Frequency: higher = better = score 5
        NTILE(5) OVER (ORDER BY frequency ASC)  AS f_score,
        -- Monetary: higher = better = score 5
        NTILE(5) OVER (ORDER BY monetary ASC)   AS m_score
    FROM rfm_base
),

-- 3.3 Segment Assignment
rfm_segmented AS (
    SELECT
        Customer_ID,
        recency_days,
        frequency,
        monetary,
        r_score,
        f_score,
        m_score,
        (r_score + f_score + m_score)           AS rfm_total,
        CONCAT(r_score, f_score, m_score)                   AS rfm_score,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4
                THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3
                AND (r_score + f_score + m_score) >= 10
                THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2
                THEN 'New Customer'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3
                THEN 'At-Risk'
            WHEN r_score <= 2
                AND (r_score + f_score + m_score) <= 7
                THEN 'Lost'
            ELSE 'Potential'
        END AS segment
    FROM rfm_scored
)

SELECT
    Customer_ID,
    ROUND(recency_days, 0)              AS recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    rfm_total,
    rfm_score,
    segment
FROM rfm_segmented
ORDER BY rfm_total DESC;

-- 3.4 Segment Summary (for Power BI Card visuals)
WITH rfm_base AS (
    SELECT
        Customer_ID,
        DATEDIFF('2024-12-31', MAX(Order_Date))      AS recency_days,
        MAX(Previous_Purchases)             AS frequency,
        ROUND(SUM(Revenue), 2)              AS monetary
    FROM customer_data
    GROUP BY Customer_ID
),
rfm_scored AS (
    SELECT
        Customer_ID, recency_days, frequency, monetary,
        CASE
            WHEN recency_days <= 146 THEN 5
            WHEN recency_days <= 292 THEN 4
            WHEN recency_days <= 438 THEN 3
            WHEN recency_days <= 584 THEN 2
            ELSE 1
        END AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)  AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)   AS m_score
    FROM rfm_base
),
rfm_segmented AS (
    SELECT *,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4
                THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3
                AND (r_score + f_score + m_score) >= 10
                THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2
                THEN 'New Customer'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3
                THEN 'At-Risk'
            WHEN r_score <= 2
                AND (r_score + f_score + m_score) <= 7
                THEN 'Lost'
            ELSE 'Potential'
        END AS segment
    FROM rfm_scored
)
SELECT
    segment,
    COUNT(*)                            AS customer_count,
    ROUND(AVG(recency_days), 1)         AS avg_recency,
    ROUND(AVG(frequency), 1)            AS avg_frequency,
    ROUND(AVG(monetary), 2)             AS avg_revenue,
    ROUND(SUM(monetary), 2)             AS total_revenue,
    ROUND(SUM(monetary) * 100.0 /
        SUM(SUM(monetary)) OVER (), 1)  AS revenue_share_pct
FROM rfm_segmented
GROUP BY segment
ORDER BY total_revenue DESC;

-- 3.5 Rank customers within each segment by Revenue
WITH rfm_base AS (
    SELECT
        c.Customer_ID, c.Age, c.Gender, c.Location, c.Category,
        DATEDIFF('2024-12-31', MAX(c.Order_Date))    AS recency_days,
        MAX(c.Previous_Purchases)           AS frequency,
        ROUND(SUM(c.Revenue), 2)            AS monetary,
        ROUND(AVG(c.Review_Rating), 2)      AS avg_rating,
        MAX(c.Subscription_Status)          AS subscription
    FROM customer_data c
    GROUP BY c.Customer_ID, c.Age, c.Gender, c.Location, c.Category
),
rfm_scored AS (
    SELECT *,
        CASE
            WHEN recency_days <= 146 THEN 5
            WHEN recency_days <= 292 THEN 4
            WHEN recency_days <= 438 THEN 3
            WHEN recency_days <= 584 THEN 2 ELSE 1
        END AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)  AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)   AS m_score
    FROM rfm_base
),
rfm_labelled AS (
    SELECT *,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3
                AND (r_score + f_score + m_score) >= 10 THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2 THEN 'New Customer'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At-Risk'
            WHEN r_score <= 2 AND (r_score + f_score + m_score) <= 7 THEN 'Lost'
            ELSE 'Potential'
        END AS segment
    FROM rfm_scored
)
SELECT
    Customer_ID, Age, Gender, Location, Category,
    ROUND(recency_days, 0)              AS recency_days,
    frequency, monetary, avg_rating,
    subscription, r_score, f_score, m_score,
    (r_score + f_score + m_score)       AS rfm_total,
    segment,
    RANK() OVER (
        PARTITION BY segment
        ORDER BY monetary DESC
    )                                   AS rank_in_segment
FROM rfm_labelled
ORDER BY segment, rank_in_segment;


-- ============================================================
-- SCRIPT 4 — CHURN ANALYTICS
-- ============================================================

-- 4.1 Days Since Last Purchase (Recency) per Customer
SELECT
    Customer_ID,
    MAX(Order_Date)                         AS last_purchase_date,
    DATEDIFF('2024-12-31', MAX(Order_Date))    AS days_since_purchase,
    CASE
        WHEN DATEDIFF('2024-12-31', MAX(Order_Date)) > 540
             THEN 'Inactive (>18 months)'
        WHEN DATEDIFF('2024-12-31', MAX(Order_Date)) > 365
             THEN 'At-Risk (>12 months)'
        WHEN DATEDIFF('2024-12-31', MAX(Order_Date)) > 180
             THEN 'Lapsing (>6 months)'
        ELSE 'Active'
    END AS activity_status
FROM customer_data
GROUP BY Customer_ID
ORDER BY days_since_purchase DESC;

-- 4.2 Churn Flag — Multi-signal scoring
WITH churn_signals AS (
    SELECT
        c.Customer_ID,
        c.Age, c.Gender, c.Location, c.Category,
        DATEDIFF('2024-12-31', MAX(c.Order_Date))  AS recency_days,
        MAX(c.Previous_Purchases)               AS frequency,
        ROUND(SUM(c.Revenue), 2)                AS monetary,
        ROUND(AVG(c.Review_Rating), 2)          AS avg_rating,
        MAX(c.Subscription_Status)              AS subscription,
        MAX(c.Frequency_of_Purchases)           AS purchase_freq,
        -- Individual risk signals
        CASE WHEN DATEDIFF('2024-12-31', MAX(c.Order_Date)) > 365
             THEN 1 ELSE 0 END                  AS signal_recency,
        CASE WHEN MAX(c.Previous_Purchases) < 20
             THEN 1 ELSE 0 END                  AS signal_low_freq,
        CASE WHEN AVG(c.Review_Rating) < 3.5
             THEN 1 ELSE 0 END                  AS signal_low_rating,
        CASE WHEN MAX(c.Subscription_Status) = 'No'
             THEN 1 ELSE 0 END                  AS signal_no_sub,
        CASE WHEN MAX(c.Frequency_of_Purchases)
             IN ('Annually','Every 3 Months','Quarterly')
             THEN 1 ELSE 0 END                  AS signal_low_cadence
    FROM customer_data c
    GROUP BY c.Customer_ID, c.Age, c.Gender, c.Location, c.Category
)
SELECT
    Customer_ID, Age, Gender, Location, Category,
    recency_days, frequency, monetary, avg_rating,
    subscription, purchase_freq,
    (signal_recency + signal_low_freq + signal_low_rating +
     signal_no_sub + signal_low_cadence)        AS churn_score,
    CASE WHEN (signal_recency + signal_low_freq + signal_low_rating +
               signal_no_sub + signal_low_cadence) >= 3
         THEN 1 ELSE 0 END                      AS churn_flag,
    CASE WHEN (signal_recency + signal_low_freq + signal_low_rating +
               signal_no_sub + signal_low_cadence) >= 4
         THEN 'Critical'
         WHEN (signal_recency + signal_low_freq + signal_low_rating +
               signal_no_sub + signal_low_cadence) >= 3
         THEN 'High Risk'
         WHEN (signal_recency + signal_low_freq + signal_low_rating +
               signal_no_sub + signal_low_cadence) = 2
         THEN 'Medium Risk'
         ELSE 'Low Risk'
    END                                         AS risk_tier
FROM churn_signals
ORDER BY churn_score DESC;

-- 4.3 Churn Rate by Segment
WITH churn_signals AS (
    SELECT
        Customer_ID,
        DATEDIFF('2024-12-31', MAX(Order_Date))    AS recency_days,
        MAX(Previous_Purchases)                 AS frequency,
        ROUND(AVG(Review_Rating), 2)            AS avg_rating,
        MAX(Subscription_Status)                AS subscription,
        MAX(Frequency_of_Purchases)             AS purchase_freq
    FROM customer_data
    GROUP BY Customer_ID
),
rfm_base AS (
    SELECT
        Customer_ID,
        DATEDIFF('2024-12-31', MAX(Order_Date))    AS recency_days,
        MAX(Previous_Purchases)                 AS frequency,
        ROUND(SUM(Revenue), 2)                  AS monetary
    FROM customer_data
    GROUP BY Customer_ID
),
rfm_scored AS (
    SELECT *,
        CASE
            WHEN recency_days <= 146 THEN 5
            WHEN recency_days <= 292 THEN 4
            WHEN recency_days <= 438 THEN 3
            WHEN recency_days <= 584 THEN 2 ELSE 1
        END AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)  AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)   AS m_score
    FROM rfm_base
),
segmented AS (
    SELECT r.*,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3
                AND (r_score + f_score + m_score) >= 10 THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2 THEN 'New Customer'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At-Risk'
            WHEN r_score <= 2 AND (r_score + f_score + m_score) <= 7 THEN 'Lost'
            ELSE 'Potential'
        END AS segment
    FROM rfm_scored r
),
churn_joined AS (
    SELECT
        s.Customer_ID, s.segment,
        cs.recency_days, cs.avg_rating, cs.subscription,
        CASE WHEN (
            CASE WHEN cs.recency_days > 180 THEN 1 ELSE 0 END +
            CASE WHEN cs.frequency < 20 THEN 1 ELSE 0 END +
            CASE WHEN cs.avg_rating < 3.5 THEN 1 ELSE 0 END +
            CASE WHEN cs.subscription = 'No' THEN 1 ELSE 0 END +
            CASE WHEN cs.purchase_freq IN ('Annually','Every 3 Months','Quarterly')
                 THEN 1 ELSE 0 END
        ) >= 3 THEN 1 ELSE 0 END AS churn_flag
    FROM segmented s
    JOIN churn_signals cs ON s.Customer_ID = cs.Customer_ID
)
SELECT
    segment,
    COUNT(*)                                        AS total_customers,
    SUM(churn_flag)                                 AS churned_count,
    ROUND(SUM(churn_flag) * 100.0 / COUNT(*), 1)   AS churn_rate_pct,
    COUNT(*) - SUM(churn_flag)                      AS retained_count,
    ROUND((COUNT(*) - SUM(churn_flag)) * 100.0 /
          COUNT(*), 1)                              AS retention_rate_pct
FROM churn_joined
GROUP BY segment
ORDER BY churn_rate_pct DESC;

-- 4.4 At-Risk Customer Win-Back List (Power BI Churn Page)
WITH churn_scores AS (
    SELECT
        c.Customer_ID, c.Age, c.Gender, c.Location, c.Category,
        MAX(c.Order_Date)                           AS last_purchase,
        DATEDIFF('2024-12-31', MAX(c.Order_Date))      AS recency_days,
        MAX(c.Previous_Purchases)                   AS frequency,
        ROUND(SUM(c.Revenue), 2)                    AS monetary,
        ROUND(AVG(c.Review_Rating), 2)              AS avg_rating,
        MAX(c.Subscription_Status)                  AS subscription,
        (CASE WHEN DATEDIFF('2024-12-31', MAX(c.Order_Date)) > 365
              THEN 1 ELSE 0 END +
         CASE WHEN MAX(c.Previous_Purchases) < 20
              THEN 1 ELSE 0 END +
         CASE WHEN AVG(c.Review_Rating) < 3.5
              THEN 1 ELSE 0 END +
         CASE WHEN MAX(c.Subscription_Status) = 'No'
              THEN 1 ELSE 0 END +
         CASE WHEN MAX(c.Frequency_of_Purchases)
              IN ('Annually','Every 3 Months','Quarterly')
              THEN 1 ELSE 0 END)                    AS churn_score
    FROM customer_data c
    GROUP BY c.Customer_ID, c.Age, c.Gender, c.Location, c.Category
)
SELECT
    Customer_ID, Age, Gender, Location, Category,
    last_purchase, recency_days, frequency, monetary,
    avg_rating, subscription, churn_score,
    CASE
        WHEN churn_score >= 4 THEN 'Critical'
        ELSE 'High Risk'
    END AS risk_tier,
    CASE
        WHEN monetary > 500
             THEN 'Priority Retention - Personal Outreach + Discount'
        WHEN subscription = 'No'
             THEN 'Offer Subscription - Email Campaign'
        WHEN avg_rating < 3.0
             THEN 'Service Recovery - Follow-up Call'
        ELSE 'Re-engagement - Loyalty Points Offer'
    END AS recommended_action
FROM churn_scores
WHERE churn_score >= 3
ORDER BY churn_score DESC, monetary DESC;

-- 4.5 Retention Rate by Month
SELECT
    DATE_FORMAT(Order_Date, '%Y-%m')               AS year_months,
    COUNT(DISTINCT Customer_ID)                 AS active_customers,
    COUNT(DISTINCT CASE
        WHEN Previous_Purchases > 0
        THEN Customer_ID END)                   AS repeat_customers,
    ROUND(COUNT(DISTINCT CASE
        WHEN Previous_Purchases > 0
        THEN Customer_ID END) * 100.0 /
        COUNT(DISTINCT Customer_ID), 1)         AS retention_rate_pct
FROM customer_data
GROUP BY year_months
ORDER BY year_months;


-- ============================================================
-- SCRIPT 5 — KPI SUMMARY VIEW
-- (Single VIEW — Power BI connects directly to this)
-- ============================================================

-- Drop view if exists
DROP VIEW IF EXISTS vw_kpi_summary;

-- Create master KPI view
CREATE VIEW vw_kpi_summary AS
WITH base AS (
    SELECT
        Customer_ID,
        Order_Date,
        Revenue,
        Review_Rating,
        Subscription_Status,
        Previous_Purchases,
        Frequency_of_Purchases,
        Category,
        Location,
        Season,
        Payment_Method,
        DATE_FORMAT(Order_Date, '%Y-%m')       AS year_months,
        DATE_FORMAT(Order_Date, '%Y')          AS year
    FROM customer_data
),
customer_metrics AS (
    SELECT
        Customer_ID,
        MAX(Order_Date)                     AS last_purchase,
        DATEDIFF('2024-12-31', MAX(Order_Date)) AS recency_days,
        MAX(Previous_Purchases)             AS frequency,
        ROUND(SUM(Revenue), 2)              AS monetary,
        ROUND(AVG(Review_Rating), 2)        AS avg_rating,
        MAX(Subscription_Status)            AS subscription
    FROM base
    GROUP BY Customer_ID
),
rfm_calc AS (
    SELECT *,
        CASE
            WHEN recency_days <= 146 THEN 5
            WHEN recency_days <= 292 THEN 4
            WHEN recency_days <= 438 THEN 3
            WHEN recency_days <= 584 THEN 2 ELSE 1
        END AS r_score,
        NTILE(5) OVER (ORDER BY frequency ASC)  AS f_score,
        NTILE(5) OVER (ORDER BY monetary ASC)   AS m_score
    FROM customer_metrics
),
segmented AS (
    SELECT *,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4
                THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3
                AND (r_score + f_score + m_score) >= 10
                THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2
                THEN 'New Customer'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3
                THEN 'At-Risk'
            WHEN r_score <= 2
                AND (r_score + f_score + m_score) <= 7
                THEN 'Lost'
            ELSE 'Potential'
        END AS segment,
        CASE WHEN (
            CASE WHEN recency_days > 180 THEN 1 ELSE 0 END +
            CASE WHEN frequency < 20 THEN 1 ELSE 0 END +
            CASE WHEN avg_rating < 3.5 THEN 1 ELSE 0 END +
            CASE WHEN subscription = 'No' THEN 1 ELSE 0 END
        ) >= 3 THEN 1 ELSE 0 END AS churn_flag
    FROM rfm_calc
)
SELECT
    -- Customer info
    s.Customer_ID,
    s.recency_days,
    s.frequency,
    s.monetary                          AS total_revenue,
    s.avg_rating,
    s.subscription,
    s.r_score,
    s.f_score,
    s.m_score,
    (s.r_score + s.f_score + s.m_score) AS rfm_total,
    s.segment,
    s.churn_flag,
    -- Aggregate KPIs (for Power BI card visuals)
    SUM(s.monetary) OVER ()             AS grand_total_revenue,
    COUNT(*) OVER ()                    AS total_customers,
    AVG(s.monetary) OVER ()             AS avg_clv,
    AVG(s.avg_rating) OVER ()           AS overall_avg_rating,
    SUM(s.churn_flag) OVER ()           AS total_churned,
    ROUND(SUM(s.churn_flag) OVER () * 100.0 /
          COUNT(*) OVER (), 1)          AS overall_churn_rate_pct,
    ROUND(SUM(CASE WHEN s.frequency > 0 THEN 1 ELSE 0 END) OVER ()
          * 100.0 / COUNT(*) OVER (), 1) AS repeat_customer_rate_pct
FROM segmented s
ORDER BY s.monetary DESC;

-- ============================================================
-- Verify the view
-- ============================================================
SELECT
    total_customers,
    ROUND(grand_total_revenue, 2)       AS total_revenue,
    ROUND(avg_clv, 2)                   AS avg_clv,
    ROUND(overall_avg_rating, 2)        AS avg_rating,
    total_churned,
    overall_churn_rate_pct              AS churn_rate_pct,
    repeat_customer_rate_pct
FROM vw_kpi_summary
LIMIT 1;

-- ============================================================
-- END OF SQL SCRIPTS
-- Phase 7 Complete → Next: Phase 8 Power BI Dashboard
-- ============================================================
