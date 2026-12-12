INSERT saas.SubscriptionPlan VALUES (1,'Starter',49.00),(2,'Growth',99.00),(3,'Scale',199.00);
WITH n AS (
    SELECT TOP (18) ROW_NUMBER() OVER (ORDER BY object_id)-1 AS i FROM sys.all_objects
)
INSERT saas.Months SELECT DATEADD(month,i,CONVERT(date,'20240101')) FROM n;
WITH n AS (
    SELECT TOP (180) ROW_NUMBER() OVER (ORDER BY object_id) AS i FROM sys.all_objects
)
INSERT saas.Account SELECT i,CHOOSE(1+i%3,'Small Business','Mid-market','Enterprise') FROM n;
WITH lifecycle AS (
    SELECT AccountId,
        DATEADD(month,AccountId%10,CONVERT(date,'20240101')) AS StartMonth,
        1+AccountId%3 AS InitialPlan,
        IIF(AccountId%4=0,12,1) AS BillingMonths
    FROM saas.Account
)
INSERT saas.SubscriptionEvent
SELECT a.AccountId,DATEADD(month,v.OffsetMonths,a.StartMonth),p.PlanId,a.BillingMonths,
       COALESCE(p.MonthlyPrice*a.BillingMonths,0)
FROM lifecycle a
CROSS APPLY (VALUES
    (0,a.InitialPlan,1),
    (3,IIF(a.InitialPlan=3,2,a.InitialPlan+1),IIF(a.AccountId%4=0,1,0)),
    (5,NULL,IIF(a.AccountId%6=0 OR a.AccountId%11=0,1,0)),
    (7,a.InitialPlan,IIF(a.AccountId%12=0,1,0))
) v(OffsetMonths,PlanId,IncludeEvent)
LEFT JOIN saas.SubscriptionPlan p ON p.PlanId=v.PlanId
WHERE v.IncludeEvent=1;
GO
