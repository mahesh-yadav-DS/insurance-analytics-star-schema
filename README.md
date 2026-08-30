# Insurance Policy & Claims Analytics — Star Schema Model

A sanitized version of the data model pattern I use to build BI reporting for UK insurance carriers. No client data — this uses a synthetic policy/claims dataset shaped like a typical retail/life insurance book.

## Why this model

Most insurance reporting starts life as flat exports from policy admin and claims systems, usually one wide table per team. That works until someone asks a cross-cutting question — loss ratio by product line and region, month over month — and every report answers it slightly differently because the logic lives in spreadsheets, not in a shared model.

This repo shows the star schema I'd build to fix that: one conformed set of dimensions, two fact tables at different grains, and a DAX measures library that keeps the business logic in one place instead of scattered across report pages.

## Structure

```
schema.sql          -- dimension and fact table DDL (T-SQL, adapts directly to Snowflake)
data_dictionary.md   -- grain, keys, and column definitions for every table
dax_measures.dax     -- the measures library: core KPIs, time intelligence, ratios
model_diagram.md     -- relationships and cardinality (text form, PBIX not included)
```

## The model

**Fact tables:**
- `fact_policy_transaction` — grain: one row per policy transaction (new business, renewal, mid-term adjustment, cancellation). This is where premium and commission figures live.
- `fact_claim` — grain: one row per claim, snapshotted daily on status. Separate from the policy fact because claims and premiums have different grains and different refresh cadences — collapsing them into one fact table is the most common mistake I see in this domain.

**Dimensions:**
- `dim_date` — standard date dimension with fiscal year support (UK insurers often run April–March)
- `dim_policy` — SCD Type 2, so premium history stays accurate even after a policyholder changes product or address
- `dim_product` - product line and underwriting tier (Motor, Home, Life, etc.)
- `dim_customer` — segment and tenure band; links to region for geographic rollups
- `dim_region` — UK region, with nation (England/Scotland/Wales/NI) for high-level splits
- `dim_claim_status` — status code plus an is_open flag, so open/closed measures don't have to filter on status text directly

## Design decisions worth explaining

**Why SCD Type 2 on `dim_policy`:** underwriting KPIs (loss ratio, retention) break silently if a policy's product tier updates in place — historical premium gets misattributed to whatever the current tier is. Type 2 keeps a new row per material change with valid-from/valid-to dates, so the fact table always joins to the version of the policy that was true at the time.

**Why claims and premiums are separate fact tables, not one:** premium transactions post monthly; claims can update daily as status changes. Forcing them into a single fact table means picking one grain and either duplicating premium rows per claim update or losing claim status history. Two facts, one shared dimension set, joined at report time — standard Kimball pattern, but it's the detail people skip when they're in a hurry.

**Why RLS isn't baked into the SQL:** row-level security here would be enforced in Power BI (via a bridge table on `dim_region` or `dim_customer` segment), not in the warehouse. Keeping it out of the DDL means this schema stays reusable outside a Power BI context too.

## What's not here

No PBIX file — I've kept this to schema + DAX + docs so it's readable without Power BI Desktop installed. The DAX in `dax_measures.dax` is written the way I'd write it in the actual model, including comments on the trickier time-intelligence measures.
