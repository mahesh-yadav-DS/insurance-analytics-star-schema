/* ============================================================
   Insurance Policy & Claims Analytics — Star Schema
   T-SQL syntax; adapts directly to Snowflake (swap IDENTITY
   for a sequence, DATETIME2 for TIMESTAMP_NTZ)
   ============================================================ */

-- ---------------------------------------------------------
-- DIM: Date
-- Standard date dimension, UK fiscal year (Apr–Mar)
-- ---------------------------------------------------------
CREATE TABLE dim_date (
    date_key            INT             PRIMARY KEY,        -- YYYYMMDD
    full_date           DATE            NOT NULL,
    day_of_week         TINYINT         NOT NULL,
    day_name            VARCHAR(10)     NOT NULL,
    month_number        TINYINT         NOT NULL,
    month_name          VARCHAR(10)     NOT NULL,
    calendar_year       SMALLINT        NOT NULL,
    fiscal_year         SMALLINT        NOT NULL,           -- FY starting April
    fiscal_quarter      TINYINT         NOT NULL,
    is_weekend          BIT             NOT NULL
);

-- ---------------------------------------------------------
-- DIM: Product
-- ---------------------------------------------------------
CREATE TABLE dim_product (
    product_key         INT IDENTITY(1,1) PRIMARY KEY,
    product_code         VARCHAR(20)     NOT NULL,
    product_name         VARCHAR(100)    NOT NULL,
    product_line          VARCHAR(50)     NOT NULL,          -- e.g. Motor, Home, Life
    underwriting_tier    VARCHAR(20)     NOT NULL
);

-- ---------------------------------------------------------
-- DIM: Region
-- ---------------------------------------------------------
CREATE TABLE dim_region (
    region_key           INT IDENTITY(1,1) PRIMARY KEY,
    region_code          VARCHAR(10)     NOT NULL,
    region_name          VARCHAR(50)     NOT NULL,
    nation                VARCHAR(30)     NOT NULL           -- England / Scotland / Wales / NI
);

-- ---------------------------------------------------------
-- DIM: Customer
-- ---------------------------------------------------------
CREATE TABLE dim_customer (
    customer_key          INT IDENTITY(1,1) PRIMARY KEY,
    customer_id            VARCHAR(20)     NOT NULL,          -- natural key from source system
    customer_segment      VARCHAR(30)     NOT NULL,          -- e.g. Retail, SME
    tenure_band            VARCHAR(20)     NOT NULL,
    region_key             INT             NOT NULL REFERENCES dim_region(region_key)
);

-- ---------------------------------------------------------
-- DIM: Claim Status
-- ---------------------------------------------------------
CREATE TABLE dim_claim_status (
    claim_status_key      INT IDENTITY(1,1) PRIMARY KEY,
    status_code             VARCHAR(20)     NOT NULL,
    status_name             VARCHAR(50)     NOT NULL,
    is_open                  BIT             NOT NULL
);

-- ---------------------------------------------------------
-- DIM: Policy (SCD Type 2)
-- New row per material change; valid_to = NULL for current version
-- ---------------------------------------------------------
CREATE TABLE dim_policy (
    policy_key             INT IDENTITY(1,1) PRIMARY KEY,
    policy_number           VARCHAR(20)     NOT NULL,          -- natural key
    product_key              INT             NOT NULL REFERENCES dim_product(product_key),
    customer_key             INT             NOT NULL REFERENCES dim_customer(customer_key),
    sum_insured                DECIMAL(12,2)   NOT NULL,
    excess_amount             DECIMAL(10,2)   NOT NULL,
    valid_from                 DATE            NOT NULL,
    valid_to                    DATE            NULL,             -- NULL = current version
    is_current                   BIT             NOT NULL DEFAULT 1
);

CREATE INDEX ix_dim_policy_number ON dim_policy(policy_number, is_current);

-- ---------------------------------------------------------
-- FACT: Policy Transaction
-- Grain: one row per policy transaction event
-- ---------------------------------------------------------
CREATE TABLE fact_policy_transaction (
    policy_transaction_key   BIGINT IDENTITY(1,1) PRIMARY KEY,
    date_key                     INT             NOT NULL REFERENCES dim_date(date_key),
    policy_key                    INT             NOT NULL REFERENCES dim_policy(policy_key),
    product_key                   INT             NOT NULL REFERENCES dim_product(product_key),
    region_key                     INT             NOT NULL REFERENCES dim_region(region_key),
    transaction_type            VARCHAR(20)     NOT NULL,      -- New Business, Renewal, MTA, Cancellation
    gross_written_premium    DECIMAL(12,2)   NOT NULL,
    commission_amount        DECIMAL(10,2)   NOT NULL,
    net_premium                    DECIMAL(12,2)   NOT NULL
);

CREATE INDEX ix_fact_policy_txn_date ON fact_policy_transaction(date_key);
CREATE INDEX ix_fact_policy_txn_policy ON fact_policy_transaction(policy_key);

-- ---------------------------------------------------------
-- FACT: Claim
-- Grain: one row per claim, status snapshotted daily
-- ---------------------------------------------------------
CREATE TABLE fact_claim (
    claim_key               BIGINT IDENTITY(1,1) PRIMARY KEY,
    date_key                    INT             NOT NULL REFERENCES dim_date(date_key),   -- snapshot date
    policy_key                   INT             NOT NULL REFERENCES dim_policy(policy_key),
    claim_status_key         INT             NOT NULL REFERENCES dim_claim_status(claim_status_key),
    claim_id                       VARCHAR(20)     NOT NULL,                                   -- natural key
    date_of_loss                  DATE            NOT NULL,
    date_reported                DATE            NOT NULL,
    incurred_amount             DECIMAL(12,2)   NOT NULL,          -- paid + outstanding reserve
    paid_amount                   DECIMAL(12,2)   NOT NULL
);

CREATE INDEX ix_fact_claim_date ON fact_claim(date_key);
CREATE INDEX ix_fact_claim_policy ON fact_claim(policy_key);
