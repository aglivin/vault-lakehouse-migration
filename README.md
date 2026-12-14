# vault-lakehouse-migration

[![ci](https://github.com/aglivin/vault-lakehouse-migration/actions/workflows/ci.yml/badge.svg)](https://github.com/aglivin/vault-lakehouse-migration/actions/workflows/ci.yml)
[![deploy](https://github.com/aglivin/vault-lakehouse-migration/actions/workflows/deploy.yml/badge.svg)](https://github.com/aglivin/vault-lakehouse-migration/actions/workflows/deploy.yml)
[![dbt docs](https://img.shields.io/badge/dbt%20docs-live%20lineage-0b63ce)](https://aglivin.github.io/vault-lakehouse-migration/)
![dbt Core](https://img.shields.io/badge/dbt%20Core-1.12-FF694B?logo=dbt&logoColor=white)
![Snowflake](https://img.shields.io/badge/Snowflake-source%20platform-29B5E8?logo=snowflake&logoColor=white)
![Databricks](https://img.shields.io/badge/Databricks-target%20platform-FF3621?logo=databricks&logoColor=white)
![Airflow](https://img.shields.io/badge/Airflow%203-Cosmos-017CEE?logo=apacheairflow&logoColor=white)

A Data Vault 2.0 warehouse that survives a source-system change and a move from Snowflake to Databricks, built with dbt Core, Airflow and GitHub Actions. All data is synthetic.

## Explore it interactively

Three clickable pages with step-by-step simulators. Click a picture to open the page.

<table>
<tr>
<td width="33%" align="center"><a href="https://aglivin.github.io/vault-lakehouse-migration/site/index.html"><img src="docs/img/site-map.png" alt="Project map"></a><br><b><a href="https://aglivin.github.io/vault-lakehouse-migration/site/index.html">Project map</a></b><br>Who does what: GitHub, Airflow, dbt, Snowflake, Databricks. Simulator: one day from pull request to reconciled marts.</td>
<td width="33%" align="center"><a href="https://aglivin.github.io/vault-lakehouse-migration/site/data-flow.html"><img src="docs/img/site-data-flow.png" alt="Data flow"></a><br><b><a href="https://aglivin.github.io/vault-lakehouse-migration/site/data-flow.html">Data flow</a></b><br>Bronze to gold, table by table, with real rows. Simulator: new customer, address change, same file twice, delete and re-create, v2 system arrives.</td>
<td width="33%" align="center"><a href="https://aglivin.github.io/vault-lakehouse-migration/site/platform.html"><img src="docs/img/site-platform.png" alt="Platform"></a><br><b><a href="https://aglivin.github.io/vault-lakehouse-migration/site/platform.html">Platform</a></b><br>Airflow assets and backfill, slim CI and deploy, Snowflake to Databricks migration with reconciliation and rollback.</td>
</tr>
</table>

**[▶ Open the interactive project map](https://aglivin.github.io/vault-lakehouse-migration/site/index.html)** · [dbt docs and live lineage](https://aglivin.github.io/vault-lakehouse-migration/)

## Scenario

A utility sells electricity and gas to residential customers. Data comes from two operational systems:

- **Billing**: contracts, meters, tariffs, invoices, invoice lines, payments
- **CRM**: customers, phone numbers, call-centre contacts

On load date 2026-01-04 both systems are replaced (Billing v1 → v2, CRM v1 → v2) with new keys and new column names. The Data Vault absorbs the change with no break in history and no change for consumers. After that, the whole warehouse moves from Snowflake to Databricks with the same dbt project.

| Area | Tool |
|---|---|
| Warehouse | Snowflake (current), Databricks with Unity Catalog (target) |
| Transformation | dbt Core, `automate_dv` (Data Vault 2.0), `dbt_utils` |
| Orchestration | Apache Airflow 3 (Astro CLI, `astronomer-cosmos`) |
| CI/CD | GitHub Actions, GitHub Pages for dbt docs |
| Quality | dbt tests and contracts, `sqlfluff`, `pytest`, `pre-commit` |

## Results

Hub, link and mart numbers measured on `snowflake_dev` after load date 2026-01-05 with `dbt show -s <analysis>`. Every number comes from a query or script in the repo.

| What | Result | Source |
|---|---|---|
| Hubs | customer 4204, contract 4153, meter 4204, invoice 7612, tariff 12 | `dbt/analyses/vault_row_counts.sql` |
| Links | customer-contract 4153, contract-meter 4153, contract-invoice 7612, invoice-tariff 7612 | `dbt/analyses/vault_row_counts.sql` |
| Mart vs expected totals | 4421 invoices, net total 461626.22, equal on `snowflake_dev` and `databricks_dev` | `dbt/analyses/mart_vs_expected_totals.sql`, table in [`docs/migration.md`](docs/migration.md#result) |
| Snowflake vs Databricks | 0 differences in 35 tables (snapshot taken before the star-schema PRs, see Known limits) | `scripts/compare_recon.py` on `data/recon/*.json` |
| Active contracts | 1851, equal to the expected total, measured on Snowflake | `dbt/tests/assert_mart_matches_expected_totals.sql` |
| dbt models | 73 | `uv run dbt ls --project-dir dbt --profiles-dir dbt --resource-type model \| wc -l` |
| dbt tests | 231 | `uv run dbt ls --project-dir dbt --profiles-dir dbt --resource-type test \| wc -l` |

## How it is built

One dbt project loads two warehouse lanes, Snowflake and Databricks. Airflow runs the loads. GitHub Actions checks and deploys them.

[![Platform: generator, Snowflake and Databricks lanes, marts and reconciliation](docs/diagrams/platform.svg)](docs/diagrams/platform.svg?raw=true)

[![Airflow DAGs and GitHub Actions](docs/diagrams/jobs.svg)](docs/diagrams/jobs.svg?raw=true)

Click a diagram to open it full size. Source of each picture: the JSON file next to it in [`docs/diagrams`](docs/diagrams).

## How data flows

Each layer is a folder of dbt models. The example models are real.

```mermaid
flowchart LR
    LAND["<b>Landing</b><br/>CSV per<br/>load date"] --> RAWT["<b>raw</b><br/>crm_v1__<br/>customers"] --> STG["<b>staging</b><br/>stg_crm_v1__<br/>customers"] --> RV["<b>raw vault</b><br/>hub_customer<br/>sat_customer_*"] --> BV["<b>business vault</b><br/>bv_customer_master<br/>pit_customer"] --> MT["<b>marts</b><br/>fct_invoice_line<br/>dim_customer"] --> CONS["<b>consumers</b><br/>billing, sales<br/>tax, call centre"]
    classDef raw fill:#fcf4ee,stroke:#e08e5a,color:#1e2540
    classDef stg fill:#f4f6f8,stroke:#90a0b4,color:#1e2540
    classDef hub fill:#edf4fc,stroke:#4c8edf,color:#1e2540
    classDef bv fill:#f0f2fc,stroke:#6d7cdf,color:#1e2540
    classDef mart fill:#fdf8ec,stroke:#e7b643,color:#1e2540
    classDef user fill:#f1f3f5,stroke:#76889e,color:#1e2540
    class LAND,RAWT raw
    class STG stg
    class RV hub
    class BV bv
    class MT mart
    class CONS user
    linkStyle default stroke:#8a93ad,stroke-width:2px
```

## Vault model

Hubs hold business keys. Links hold relationships. Satellites hold history.

[![Vault model: hubs, links, satellites and business vault](docs/diagrams/vault-model.svg)](docs/diagrams/vault-model.svg?raw=true)

More diagrams (source change, CI/CD, Airflow): [`docs/vault-model.md`](docs/vault-model.md).

## Quick start

```bash
git clone https://github.com/aglivin/vault-lakehouse-migration.git
cd vault-lakehouse-migration
uv sync
uv run python -m data_generator
uv run pytest -q
```

This part needs no cloud account. It creates the synthetic source files and runs the Python tests. To build the warehouse on Snowflake or Databricks, follow [`docs/getting-started.md`](docs/getting-started.md).

## Where to start

| You are | Open first | Then |
|---|---|---|
| Analyst | [`dbt/models/marts`](dbt/models/marts) and the metrics in [`_exposures.yml`](dbt/models/marts/_exposures.yml) | The [dbt docs](https://aglivin.github.io/vault-lakehouse-migration/) for lineage and column descriptions |
| Engineer | [`dbt/models/raw_vault`](dbt/models/raw_vault) | [`dbt/macros`](dbt/macros), [`docs/loading.md`](docs/loading.md), then [Getting started](docs/getting-started.md) |
| Reviewer | [`.github/workflows/ci.yml`](.github/workflows/ci.yml) | [`dbt/tests`](dbt/tests), [`data/recon`](data/recon), [`docs/source-change.md`](docs/source-change.md) |

A 5-minute tour:

1. [Source change](docs/source-change.md): Billing and CRM v1 are replaced by v2, and the marts do not change.
2. [Migration](docs/migration.md): one dbt project on both platforms; dialect gaps live in dispatch macros.
3. [Cut-over and rollback](docs/cutover.md): parallel run, reconciliation, go/no-go rule.
4. [Performance](docs/performance.md): clustering and incremental strategies, measured from query history.
5. [Airflow DAGs](docs/airflow.md): asset scheduling, alerts, backfill ([graph](docs/img/airflow_graph.png)).
6. [CI](.github/workflows/ci.yml): lint, slim build against the prod manifest, attribution check.

How AI tooling was used: [`docs/ai-notes.md`](docs/ai-notes.md).

## Repository map

| Folder | What is stored | Open first |
|---|---|---|
| `data_generator/` | Synthetic sources: Billing v1/v2, CRM v1/v2, CDC changes, expected totals | [`world.py`](data_generator/world.py) |
| `dbt/models/staging` | Staging views per source system | [`stg_crm_v1__customers.sql`](dbt/models/staging/crm_v1/stg_crm_v1__customers.sql) |
| `dbt/models/raw_vault` | Hubs, links, same-as links, satellites | [`hub_customer.sql`](dbt/models/raw_vault/hubs/hub_customer.sql) |
| `dbt/models/business_vault` | Master models, contract status, PIT and bridge tables | [`bv_customer_master.sql`](dbt/models/business_vault/bv_customer_master.sql) |
| `dbt/models/marts` | Star schema and data products with contracts and exposures | [`fct_invoice_line.sql`](dbt/models/marts/core/fct_invoice_line.sql) |
| `dbt/models/recon` | Per-table stats for platform comparison | [`recon__table_stats.sql`](dbt/models/recon/recon__table_stats.sql) |
| `dbt/models/perf` | Incremental strategy probe, disabled by default | [`perf_invoice_line_incremental.sql`](dbt/models/perf/perf_invoice_line_incremental.sql) |
| `dbt/macros` | Raw loading, staging, cross-database helpers, load-date rule, CI cleanup | [`month_trunc.sql`](dbt/macros/compat/month_trunc.sql) |
| `dbt/analyses` | Queries behind the numbers in this repo | [`vault_row_counts.sql`](dbt/analyses/vault_row_counts.sql) |
| `dbt/tests` | Singular tests: reconciliation, history, source change | [`assert_mart_matches_expected_totals.sql`](dbt/tests/assert_mart_matches_expected_totals.sql) |
| `airflow/` | Astro project with the DAGs `vdwh_ingest` and `vdwh_transform` | [`vdwh_transform.py`](airflow/dags/vdwh_transform.py) |
| `scripts/` | Landing upload, per-date build, rerun check, platform comparison | [`build_by_load_date.sh`](scripts/build_by_load_date.sh) |
| `.github/workflows` | CI, deploy, attribution check | [`ci.yml`](.github/workflows/ci.yml) |
| `docs/` | Source change, migration, cut-over, loading, Airflow, performance, diagrams | [`source-change.md`](docs/source-change.md) |
| `data/recon` | Committed `recon__table_stats` output of both platforms | [`snowflake_dev.json`](data/recon/snowflake_dev.json) |
| `tests/` | pytest for the generator, upload and recon scripts | [`test_compare_recon.py`](tests/test_compare_recon.py) |

## Layers

| Layer | Path | Models | What it holds |
|---|---|---|---|
| Staging | `dbt/models/staging` | 21 | Views over raw tables for Billing v1/v2 and CRM v1/v2, with hash keys and hashdiffs |
| Raw vault | `dbt/models/raw_vault` | 31 | 5 hubs, 4 links, 4 non-historised links (contact, payment), 5 same-as links, satellites, effectivity and status tracking |
| Business vault | `dbt/models/business_vault` | 8 | One master model per entity, contract status, PIT and bridge tables |
| Marts | `dbt/models/marts` | 12 | Star schema and four data products: billing, sales, tax, call centre |
| Recon | `dbt/models/recon` | 1 | `recon__table_stats`, one row per table, used to compare platforms |
| Perf | `dbt/models/perf` | 0 | `perf_invoice_line_incremental`, disabled unless `perf_strategy` is set |
| Total | `dbt/models` | 73 | |

Source of the counts, run once per layer (here `marts`):

```bash
uv run dbt ls --project-dir dbt --profiles-dir dbt --target snowflake_dev --resource-type model --select path:models/marts -q | wc -l
```

## Known limits

- Databricks: the Unity Catalog metastore table quota of the free workspace is full (dropped tables still count until their retention ends). Models added after the reconciliation snapshot are built and tested on Snowflake only. In one local Astro run on 2026-11-15 (PR #29), the Airflow target switch ran 91 of 92 tasks green on Databricks; the last task needs a new table.
- Performance: only X-Small and 2X-Small warehouses were measured, so there is no full sizing comparison.
- Volumes are small (2000 customers by default, 50 000 for the performance runs).

All phases and the two open items: [`docs/roadmap.md`](docs/roadmap.md).

## Third-party content

The license covers the files in this repository. It does not cover the packages that the project installs (`automate_dv`, `dbt_utils`, dbt, Airflow) or the dbt docs pages that dbt generates for GitHub Pages.

## Author and license

Created by Andrei Glivinschi ([@aglivin](https://github.com/aglivin)). The code and the documentation are open under the [MIT License](LICENSE): you can use and change them, but the copyright notice with the author name must stay in every copy.
