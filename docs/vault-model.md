# Vault model

Hubs hold business keys. Links hold relationships. Satellites hold history. Names are the real dbt models.

[![Vault model: hubs, links, satellites and business vault](diagrams/vault-model.svg)](diagrams/vault-model.svg?raw=true)

Not drawn: the non-historised links `nhl_contact_crm_v1`, `nhl_contact_crm_v2`, `nhl_payment_billing_v1` and `nhl_payment_billing_v2`.

<details>
<summary><strong>Source change v1 to v2</strong></summary>

From 2026-01-04 (dbt var `cutover_date`) the data comes from Billing v2 and CRM v2. Details and numbers: [`docs/source-change.md`](source-change.md).

[![Source change and migration timeline](diagrams/migration.svg)](diagrams/migration.svg?raw=true)

| Layer | Before (v1) | After (v2) | Result for consumers |
|---|---|---|---|
| Raw | `raw.billing_v1__*`, `raw.crm_v1__*` | new `raw.billing_v2__*`, `raw.crm_v2__*`, key_map; v1 raw gets no new rows | history kept |
| Staging | `stg_billing_v1__*`, `stg_crm_v1__*` | new `stg_billing_v2__*`, `stg_crm_v2__*`, `stg_*__key_map` | same hub key columns |
| Hubs and links | read v1 staging | same hubs and links also read v2 staging | no new hubs |
| Same-as links | none | `sal_*` from key_map: v1 key and v2 key of one entity | keys never rewritten |
| Satellites | `sat_*_v1`, `sts_contract` | `sat_*_v2`; v1 satellites closed; `sts_contract` reads v2 | history unbroken |
| Business vault | `bv_*_master` = hub key | v1 key is master for a v2 key with a `sal_*` row | one key per entity |
| Marts | `fct_invoice_line`, `dim_tariff` | read v1 and v2 satellites through master keys | same columns and grain |

```mermaid
flowchart LR
    subgraph V1["Until 2026-01-03"]
        B1["Billing v1 and CRM v1<br/>stg_billing_v1__*, stg_crm_v1__*"]
    end
    subgraph V2["From 2026-01-04"]
        B2["Billing v2 and CRM v2<br/>stg_billing_v2__*, stg_crm_v2__*"]
        KM["stg_billing_v2__key_map<br/>stg_crm_v2__key_map"]
    end
    HUB["Hubs and links<br/>v1 and v2 keys in the same table"]
    SAL["sal_customer, sal_contract, sal_invoice, sal_tariff, sal_meter<br/>one row per key_map row"]
    S1["v1 satellites<br/>closed, not dropped"]
    S2["New _v2 satellites<br/>v2 column names"]
    BV["bv_customer_master, bv_contract_master, bv_invoice_master, bv_tariff_master, bv_meter_master<br/>one key per business entity"]
    MART["Marts unchanged<br/>same columns and grain"]
    B1 --> HUB
    B2 --> HUB
    KM --> SAL
    HUB --> SAL
    B1 --> S1
    B2 --> S2
    SAL --> BV
    S1 --> BV
    S2 --> BV
    HUB --> BV
    BV --> MART
    classDef stg fill:#f4f6f8,stroke:#90a0b4,color:#1e2540
    classDef hub fill:#edf4fc,stroke:#4c8edf,color:#1e2540
    classDef link fill:#eaf7fb,stroke:#30add6,color:#1e2540
    classDef sat fill:#f4f6f8,stroke:#90a0b4,color:#1e2540
    classDef bv fill:#f0f2fc,stroke:#6d7cdf,color:#1e2540
    classDef mart fill:#fdf8ec,stroke:#e7b643,color:#1e2540
    class B1,B2,KM stg
    class HUB hub
    class SAL link
    class S1,S2 sat
    class BV bv
    class MART mart
    style V1 fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    style V2 fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    linkStyle default stroke:#8a93ad,stroke-width:2px
```

</details>

<details>
<summary><strong>Migration and cut-over</strong></summary>

Plan, go/no-go rule and rollback: [`docs/cutover.md`](cutover.md). Platform differences: [`docs/migration.md`](migration.md).

```mermaid
flowchart LR
    P["Parallel run<br/>both platforms load the same files"] --> R["Daily recon<br/>recon__table_stats and compare_recon.py"]
    R --> G{"Go/no-go<br/>0 differences for N load dates"}
    G -- no --> F["Fix the cause<br/>N restarts from 0"] --> P
    G -- go --> C["Switch consumers<br/>marts, business vault, raw vault"]
    C --> L["Switch loader<br/>Airflow DBT_TARGET=databricks"]
    L --> W["Rollback window 14 days<br/>Snowflake loads continue, recon daily"]
    W --> E["Stop Snowflake loads<br/>keep a final export"]
    W -. "recon difference, failed build or wrong numbers" .-> B["Rollback<br/>consumers back to Snowflake"]
    classDef dbx fill:#fdf3ee,stroke:#ee8a54,color:#1e2540
    classDef sat fill:#f4f6f8,stroke:#90a0b4,color:#1e2540
    classDef af fill:#fcf3f4,stroke:#e08795,color:#1e2540
    classDef mart fill:#fdf8ec,stroke:#e7b643,color:#1e2540
    class P,C,E,W mart
    class R,G sat
    class F,B dbx
    class L af
    linkStyle default stroke:#8a93ad,stroke-width:2px
```

</details>

<details>
<summary><strong>CI/CD</strong></summary>

Workflows: [`ci.yml`](../.github/workflows/ci.yml), [`attribution.yml`](../.github/workflows/attribution.yml), [`deploy.yml`](../.github/workflows/deploy.yml).

```mermaid
flowchart LR
    subgraph PRF["Pull request"]
        CH["checks<br/>sqlfluff lint, dbt parse, pytest"]
        SL["dbt-slim<br/>state:modified+ with defer<br/>schema ci_pr_N"]
        NA["no-ai-attribution"]
        CH --> WAIT["wait for a running deploy"] --> FET["fetch prod manifest<br/>from GitHub Pages"] --> SL
    end
    subgraph MN["Push to main"]
        BP["build-prod<br/>build one load date at a time<br/>dbt docs generate"] --> PD["publish-docs<br/>GitHub Pages"]
    end
    PD -. "manifest.json" .-> FET
    classDef gh fill:#f0f1f3,stroke:#677284,color:#1e2540
    classDef prod fill:#fdf8ec,stroke:#e7b643,color:#1e2540
    class CH,SL,NA,WAIT,FET gh
    class BP,PD prod
    style PRF fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    style MN fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    linkStyle default stroke:#8a93ad,stroke-width:2px
```

</details>

<details>
<summary><strong>Airflow</strong></summary>

Details, alerts, backfill and target switch: [`docs/airflow.md`](airflow.md). Graph: [`docs/img/airflow_graph.png`](img/airflow_graph.png).

```mermaid
flowchart LR
    subgraph ING["DAG vdwh_ingest"]
        LRAW["load_raw"] --> WAIT["wait_for_idle_transform"] --> PUB["publish_raw_landed"]
    end
    PUB --> AST(["Asset vdwh/raw_landed<br/>extra load_date"])
    AST --> RLD
    subgraph TRF["DAG vdwh_transform"]
        RLD["resolve_load_date"] --> SEED["dbt_seed"] --> ST["staging"] --> RV["raw_vault"] --> BV["business_vault"] --> MA["marts"] --> XT["cross_layer_tests"]
    end
    classDef af fill:#fcf3f4,stroke:#e08795,color:#1e2540
    classDef asset fill:#f3f3fc,stroke:#8b85de,color:#1e2540
    class LRAW,WAIT,PUB,RLD,SEED,ST,RV,BV,MA,XT af
    class AST asset
    style ING fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    style TRF fill:#f7f8fc,stroke:#dfe3ef,color:#1e2540
    linkStyle default stroke:#8a93ad,stroke-width:2px
```

The four layer nodes are Cosmos task groups with one task per dbt model. `wait_for_idle_transform` holds the next event until the previous transform run ends, so each run gets one load date.

</details>
