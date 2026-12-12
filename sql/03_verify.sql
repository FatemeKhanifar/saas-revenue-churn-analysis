IF EXISTS (
    SELECT 1 FROM saas.vAccountMonth
    WHERE OpeningMRR + NewMRR + ReactivatedMRR + ExpansionMRR - ContractionMRR - ChurnMRR <> MRR
) THROW 52000, 'Account movement bridge does not reconcile.', 1;
IF EXISTS (
    SELECT 1 FROM saas.vMonthly
    WHERE OpeningMRR + NewMRR + ReactivatedMRR + ExpansionMRR - ContractionMRR - ChurnMRR <> ClosingMRR
    OR ARR<>12*ClosingMRR OR GRR>NRR OR GRR NOT BETWEEN 0 AND 1
) THROW 52001, 'Monthly revenue or retention does not reconcile.', 1;
IF EXISTS (SELECT 1 FROM saas.vCohort WHERE ActiveLogos>OriginalLogos OR (MonthsSinceFirstPayment=0 AND ActiveLogos<>OriginalLogos))
    THROW 52002, 'Cohort counts do not reconcile.', 1;
IF NOT EXISTS (SELECT 1 FROM saas.vMonthly WHERE NewMRR>0)
OR NOT EXISTS (SELECT 1 FROM saas.vMonthly WHERE ChurnMRR>0)
OR NOT EXISTS (SELECT 1 FROM saas.vMonthly WHERE ExpansionMRR>0)
OR NOT EXISTS (SELECT 1 FROM saas.vMonthly WHERE ContractionMRR>0)
OR NOT EXISTS (SELECT 1 FROM saas.vMonthly WHERE ReactivatedMRR>0)
    THROW 52003, 'Fixture does not exercise all MRR movements.', 1;
WITH expected AS (
    SELECT AccountId,EffectiveMonth,LEAD(EffectiveMonth,1,'20991201') OVER (PARTITION BY AccountId ORDER BY EffectiveMonth) AS EndMonth,
        CONVERT(decimal(14,2),ContractAmount/BillingMonths) AS MRR
    FROM saas.SubscriptionEvent
)
SELECT m.MonthStart,COALESCE(SUM(e.MRR),0) AS ClosingMRR INTO #expectedMonthly
FROM saas.Months m LEFT JOIN expected e ON m.MonthStart>=e.EffectiveMonth AND m.MonthStart<e.EndMonth
GROUP BY m.MonthStart;
IF EXISTS (
    SELECT MonthStart,ClosingMRR FROM #expectedMonthly
    EXCEPT SELECT MonthStart,SUM(ClosingMRR) FROM saas.vMonthly GROUP BY MonthStart
) THROW 52004, 'Monthly MRR disagrees with effective-dated source intervals.', 1;
SELECT TOP (1) MonthStart,SUM(ClosingMRR) AS ClosingMRR,SUM(ARR) AS ARR,SUM(ClosingLogos) AS ClosingLogos
FROM saas.vMonthly GROUP BY MonthStart ORDER BY MonthStart DESC;
GO
