SET XACT_ABORT ON;
GO
IF SCHEMA_ID('saas') IS NULL EXEC('CREATE SCHEMA saas');
GO
CREATE TABLE saas.Account (
    AccountId int CONSTRAINT PK_Account PRIMARY KEY,
    Segment varchar(20) NOT NULL
);
CREATE TABLE saas.SubscriptionPlan (
    PlanId tinyint CONSTRAINT PK_Plan PRIMARY KEY,
    PlanName varchar(30) NOT NULL,
    MonthlyPrice decimal(10,2) NOT NULL CHECK (MonthlyPrice>0)
);
CREATE TABLE saas.SubscriptionEvent (
    AccountId int NOT NULL REFERENCES saas.Account(AccountId),
    EffectiveMonth date NOT NULL CHECK (DAY(EffectiveMonth)=1),
    PlanId tinyint NULL REFERENCES saas.SubscriptionPlan(PlanId),
    BillingMonths tinyint NOT NULL CHECK (BillingMonths IN (1,12)),
    ContractAmount decimal(12,2) NOT NULL,
    CONSTRAINT PK_SubscriptionEvent PRIMARY KEY (AccountId,EffectiveMonth),
    CONSTRAINT CK_SubscriptionAmount CHECK (
        (PlanId IS NULL AND ContractAmount=0) OR (PlanId IS NOT NULL AND ContractAmount>0)
    )
);
CREATE TABLE saas.Months (
    MonthStart date CONSTRAINT PK_Month PRIMARY KEY CHECK (DAY(MonthStart)=1)
);
GO
CREATE OR ALTER VIEW saas.vAccountMonth AS
WITH snapshot AS (
    SELECT a.AccountId,a.Segment,m.MonthStart,e.PlanId,
        CONVERT(decimal(14,2),COALESCE(e.ContractAmount / NULLIF(e.BillingMonths,0),0)) AS MRR
    FROM saas.Account a CROSS JOIN saas.Months m
    OUTER APPLY (
        SELECT TOP (1) PlanId,ContractAmount,BillingMonths
        FROM saas.SubscriptionEvent e
        WHERE e.AccountId=a.AccountId AND e.EffectiveMonth<=m.MonthStart
        ORDER BY e.EffectiveMonth DESC
    ) e
), history AS (
    SELECT *,LAG(MRR,1,0) OVER (PARTITION BY AccountId ORDER BY MonthStart) AS OpeningMRR,
        MIN(CASE WHEN MRR>0 THEN MonthStart END) OVER (PARTITION BY AccountId) AS FirstPaidMonth
    FROM snapshot
)
SELECT *,
    CASE WHEN OpeningMRR=0 AND MRR>0 AND FirstPaidMonth=MonthStart THEN MRR ELSE 0 END AS NewMRR,
    CASE WHEN OpeningMRR=0 AND MRR>0 AND FirstPaidMonth<MonthStart THEN MRR ELSE 0 END AS ReactivatedMRR,
    CASE WHEN OpeningMRR>0 AND MRR>OpeningMRR THEN MRR-OpeningMRR ELSE 0 END AS ExpansionMRR,
    CASE WHEN MRR>0 AND MRR<OpeningMRR THEN OpeningMRR-MRR ELSE 0 END AS ContractionMRR,
    CASE WHEN OpeningMRR>0 AND MRR=0 THEN OpeningMRR ELSE 0 END AS ChurnMRR
FROM history;
GO
CREATE OR ALTER VIEW saas.vMonthly AS
WITH monthly AS (
    SELECT MonthStart,Segment,SUM(OpeningMRR) AS OpeningMRR,SUM(MRR) AS ClosingMRR,
           SUM(NewMRR) AS NewMRR,SUM(ReactivatedMRR) AS ReactivatedMRR,SUM(ExpansionMRR) AS ExpansionMRR,
           SUM(ContractionMRR) AS ContractionMRR,SUM(ChurnMRR) AS ChurnMRR,
           SUM(CASE WHEN OpeningMRR>0 THEN 1 ELSE 0 END) AS OpeningLogos,
           SUM(CASE WHEN MRR>0 THEN 1 ELSE 0 END) AS ClosingLogos,
           SUM(CASE WHEN ChurnMRR>0 THEN 1 ELSE 0 END) AS ChurnedLogos
    FROM saas.vAccountMonth GROUP BY MonthStart,Segment
)
SELECT *,12*ClosingMRR AS ARR,
    CONVERT(decimal(12,6),1.0*ChurnedLogos/NULLIF(OpeningLogos,0)) AS LogoChurnRate,
    CONVERT(decimal(12,6),ChurnMRR/NULLIF(OpeningMRR,0)) AS RevenueChurnRate,
    CONVERT(decimal(12,6),(OpeningMRR+ExpansionMRR-ContractionMRR-ChurnMRR)/NULLIF(OpeningMRR,0)) AS NRR,
    CONVERT(decimal(12,6),(OpeningMRR-ContractionMRR-ChurnMRR)/NULLIF(OpeningMRR,0)) AS GRR
FROM monthly;
GO
CREATE OR ALTER VIEW saas.vCohort AS
SELECT FirstPaidMonth,MonthStart,DATEDIFF(month,FirstPaidMonth,MonthStart) AS MonthsSinceFirstPayment,
    COUNT(*) AS OriginalLogos, SUM(CASE WHEN MRR>0 THEN 1 ELSE 0 END) AS ActiveLogos,
    CONVERT(decimal(12,6),AVG(CASE WHEN MRR>0 THEN 1.0 ELSE 0.0 END)) AS ActiveRetention
FROM saas.vAccountMonth WHERE MonthStart>=FirstPaidMonth
GROUP BY FirstPaidMonth,MonthStart;
GO
