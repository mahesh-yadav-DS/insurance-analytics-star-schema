# Model Relationships

```
                         dim_date
                            |
                            | (1:*)
                            |
    dim_product ----*--- fact_policy_transaction ---*---- dim_region
                            |
                            | policy_key (*:1)
                            |
                        dim_policy ----*:1---- dim_product
                            |               \
                            |                *:1
                            |                  \
                            | policy_key       dim_customer ---*:1--- dim_region
                            | (1:*)
                            |
                        fact_claim ---*:1--- dim_claim_status
                            |
                            | date_key (*:1)
                            |
                         dim_date
```

## Cardinality notes

- `dim_date` → both fact tables: one-to-many, single active relationship each. If a "date of loss" analysis is needed against `fact_claim` in addition to snapshot-date analysis, that's a second relationship to `dim_date` — kept inactive by default and activated in specific DAX measures with `USERELATIONSHIP()`, rather than switching the whole model's default date behavior.
- `dim_policy` → `fact_policy_transaction`: one-to-many. Because `dim_policy` is SCD Type 2, this join naturally picks up the correct historical version as long as the ETL stamps each transaction with the policy_key that was current *at the time of the transaction* — not today's current version. This is the detail that breaks reports if the ETL gets it wrong.
- `dim_customer` → `dim_policy`: many-to-one, not a direct fact relationship. Customer-level rollups go through `dim_policy`.
- Both fact tables share `dim_date`, `dim_policy`, and `dim_region` as conformed dimensions — this is what makes it possible to build a single "policy vs. claims" report page without duplicating logic.

## Star, not snowflake

Every dimension here is denormalized (no dim-to-dim joins except the harmless customer→region lookup at build time). Power BI's VertiPaq engine is optimized for wide, flat dimension tables — snowflaking dimensions to save storage is a SQL-Server-OLTP habit that actively hurts DAX performance.
