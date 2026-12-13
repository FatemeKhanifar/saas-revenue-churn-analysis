# SaaS Revenue and Churn Analysis

An effective-dated SQL Server subscription model for a fictional B2B SaaS service. The deterministic source has 180 accounts, 284 changes and 18 reporting months. The original course dataset and usage rights could not be verified. The case-study idea is attributed to the [Analyst Builder catalog](https://analystbuilder.com/projects). No course data are bundled.

## Model and KPIs

The account, plan and month dimensions support a fact view at account-month grain. The latest effective billing event determines closing MRR, normalized by one or twelve months. A cancellation has zero MRR. ARR is 12 × closing MRR. A dormant returning account contributes reactivated MRR, separate from first-time acquisition. The opening cohort drives logo churn and both revenue retention ratios. NRR includes expansion and GRR excludes it. Missing opening revenue returns blank.

Cohort retention is the fraction of original cohort accounts active at each month end, including reactivated accounts. It measures active status rather than uninterrupted survival. The fixture records subscription changes only. It supports segment descriptions and no conclusion about why customers cancelled.

## Run

~~~powershell
sqlcmd -S '.\SQLEXPRESS' -E -C -b -I -Q 'CREATE DATABASE PortfolioSaaSRevenueDemo;'
Get-ChildItem sql/*.sql | Sort-Object Name | ForEach-Object {
    sqlcmd -S '.\SQLEXPRESS' -d PortfolioSaaSRevenueDemo -E -C -b -I -i $_.FullName
    if ($LASTEXITCODE -ne 0) { throw "Failed: $($_.Name)" }
}
~~~

SQL Server 2025 verified the MRR bridge at account and segment-month grain, five movement types, cohort bounds and effective-dated source interval reconciliation. June 2025 closed at 18,349.00 MRR, 220,188.00 ARR and 151 paid accounts. These figures describe the fictional fixture.

Developed on 12 December 2026 with AI assistance. [Persian interview guide](INTERVIEW_GUIDE_FA.md)

## Power BI

Open [SaaSRevenue.pbip](powerbi/SaaSRevenue.pbip) in standard Power BI Desktop. Its three pages cover revenue and retention, movements, and cohorts. KPIs read the latest month in context. The source-controlled model embeds SQL Server aggregates, and the cohort page uses observed active retention at each cohort age.

[The DAX verification query](powerbi/verify.dax) ran in standard Power BI Desktop and matched 18,349.00 MRR, 220,188.00 ARR, 151 paid accounts and 100% cohort retention at entry. Desktop displayed the closing revenue and churn trends, the separate positive and negative MRR movement charts, and the cohort retention points.

View the Desktop captures for [Revenue and retention](docs/screenshots/revenue-and-retention.png), [MRR movements](docs/screenshots/mrr-movements.png), and [Cohorts](docs/screenshots/cohorts.png).
