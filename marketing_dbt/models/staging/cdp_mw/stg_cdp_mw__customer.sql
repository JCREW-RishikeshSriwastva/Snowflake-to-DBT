with source as (

    select * from {{ source('cdp_mw', 'customer') }}

),

renamed as (

    select
        id as id,
        company as company,
        email as email,
        state as state,
        age as age,
        emailstatus as emailstatus,
        gender as gender,
        donotemail as donotemail,
        donotmail as donotmail,
        source as source,
        c_loyaltyid as c_loyaltyid,
        c_loyaltyflag as c_loyaltyflag,
        c_loyaltytier as c_loyaltytier,
        c_loyaltysignupstore as c_loyaltysignupstore,
        c_loyaltysignupchannel as c_loyaltysignupchannel,
        c_employeeflag as c_employeeflag,
        c_rewarddollarsavailable as c_rewarddollarsavailable,
        c_loyaltypointsredeemed as c_loyaltypointsredeemed,
        c_loyaltypointsexpired as c_loyaltypointsexpired,
        c_loyaltysignupdate as c_loyaltysignupdate,
        c_loyaltynextpointexpirationdate as c_loyaltynextpointexpirationdate,
        c_lastredemptiondate as c_lastredemptiondate,
        c_suspectflag as c_suspectflag,
        c_employeestartdate as c_employeestartdate,
        c_employeeenddate as c_employeeenddate,
        c_mostcommonchannel as c_mostcommonchannel,
        c_prioreoytier as c_prioreoytier,
        c_nextrewardexpirationdate as c_nextrewardexpirationdate,
        c_rewardsexpired as c_rewardsexpired,
        c_dschurnsegment as c_dschurnsegment,
        c_dsclvrevenue1year as c_dsclvrevenue1year,
        c_dsclvprofit1year as c_dsclvprofit1year,
        c_dsdiscountsensitivitysegment as c_dsdiscountsensitivitysegment,
        c_dsdepartmentaffinity1 as c_dsdepartmentaffinity1,
        c_dsdepartmentaffinity2 as c_dsdepartmentaffinity2,
        c_dsdepartmentaffinity3 as c_dsdepartmentaffinity3,
        c_dsclassaffinity1 as c_dsclassaffinity1,
        c_dsclassaffinity2 as c_dsclassaffinity2,
        c_dsclassaffinity3 as c_dsclassaffinity3,
        c_dsflex2 as c_dsflex2,
        c_dsflex3 as c_dsflex3,
        c_dsflex4 as c_dsflex4,
        c_dsflex5 as c_dsflex5
    from source

)

select * from renamed
