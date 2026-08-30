# Data Dictionary

## dim_date
| Column | Type | Notes |
|---|---|---|
| date_key | INT (PK) | Format YYYYMMDD |
| full_date | DATE | |
| fiscal_year | SMALLINT | FY starts April 1 |
| fiscal_quarter | TINYINT | 1–4, aligned to fiscal year |

## dim_product
| Column | Type | Notes |
|---|---|---|
| product_key | INT (PK) | Surrogate key |
| product_line | VARCHAR(50) | Motor / Home / Life / etc. |
| underwriting_tier | VARCHAR(20) | Risk tier used in pricing |

## dim_region
Grain: one row per UK region. `nation` splits England/Scotland/Wales/NI for reporting rollups.

## dim_customer
Grain: one row per customer. `tenure_band` is a derived bucket (e.g. 0-1yr, 1-3yr, 3yr+) computed in the ETL layer, not stored as raw dates, to keep the DAX model simpler.

## dim_claim_status
Grain: one row per status code. `is_open` drives the Open/Closed Claims measures directly rather than filtering on status text, so the DAX doesn't break if status labels change.

## dim_policy — SCD Type 2
Grain: one row per policy **version**. A policy with 3 mid-term adjustments has 4 rows (original + 3 changes), all sharing `policy_number` but with distinct `policy_key`, `valid_from`, `valid_to`.

| Column | Type | Notes |
|---|---|---|
| policy_key | INT (PK) | Surrogate — this is what facts join to |
| policy_number | VARCHAR(20) | Natural key — stays constant across versions |
| valid_from / valid_to | DATE | valid_to = NULL means current version |
| is_current | BIT | Convenience flag, redundant with valid_to but faster to filter on |

## fact_policy_transaction
**Grain: one row per policy transaction event** (new business, renewal, mid-term adjustment, cancellation).

| Column | Type | Notes |
|---|---|---|
| transaction_type | VARCHAR(20) | New Business / Renewal / MTA / Cancellation |
| gross_written_premium | DECIMAL(12,2) | GWP before commission |
| net_premium | DECIMAL(12,2) | GWP minus commission |

## fact_claim
**Grain: one row per claim, snapshotted daily on status.** This means the same `claim_id` appears multiple times across different `date_key` values as its status changes — intentional, so status-in-time analysis (e.g. "how many claims were open as of March 31") works without extra logic.

| Column | Type | Notes |
|---|---|---|
| date_key | INT | Snapshot date, not date of loss |
| date_of_loss | DATE | When the incident happened |
| date_reported | DATE | When it was reported — gap between the two is itself a useful metric |
| incurred_amount | DECIMAL(12,2) | Paid + outstanding reserve |
| paid_amount | DECIMAL(12,2) | Cash paid to date |
