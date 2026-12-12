with v2_cutover as (
    select min(load_datetime) as load_datetime
    from {{ ref('sat_contract_details_billing_v2') }}
    having min(load_datetime) is not null
),

latest_v1_status as (
    select
        sts.contract_hk,
        sts.status
    from {{ ref('sts_contract') }} as sts
    cross join v2_cutover
    where sts.load_datetime < v2_cutover.load_datetime
    qualify
        row_number() over (
            partition by sts.contract_hk
            order by sts.load_datetime desc
        ) = 1
),

latest_v1_details as (
    select
        contract_hk,
        status
    from {{ ref('sat_contract_details_billing_v1') }}
    qualify
        row_number() over (
            partition by contract_hk
            order by load_datetime desc
        ) = 1
),

missing_in_v2 as (
    select
        latest_v1_details.contract_hk,
        v2_cutover.load_datetime
    from latest_v1_details
    inner join latest_v1_status
        on latest_v1_details.contract_hk = latest_v1_status.contract_hk
    cross join v2_cutover
    left join {{ ref('sal_contract') }} as sal
        on latest_v1_details.contract_hk = sal.contract_hk
    where
        latest_v1_status.status <> 'D'
        and latest_v1_details.status = 'active'
        and sal.contract_hk is null
)

select
    master.master_contract_hk,
    sts.load_datetime,
    sts.status
from {{ ref('sts_contract') }} as sts
inner join {{ ref('bv_contract_master') }} as master
    on sts.contract_hk = master.contract_hk
union all
select
    contract_hk as master_contract_hk,
    load_datetime,
    'D' as status
from missing_in_v2
