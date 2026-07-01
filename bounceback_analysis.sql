/* ============================================================================
   SPONSOR RE-ENGAGEMENT ("BOUNCEBACK") JOURNEY ANALYSIS
   ----------------------------------------------------------------------------
   Author   : [Your Name]
   Context  : Portfolio recreation of a nonprofit CRM analytics project
              (child-sponsorship "bounceback" reply/gift program). Table
              structure, flags and logic mirror a real 6-source-system
              donor-marketing dataset; all data below is SYNTHETIC and
              organisation/vendor names have been generalised, since the
              original source data is confidential.
   Platform : T-SQL (SQL Server) syntax
   Sections :
     1. Schema        - 6 source tables (Audience, Contact, Response,
                         Demographics, Portal, Child-Letter)
     2. Sample Data    - representative synthetic rows
     3. Data Cleaning  - standardising flags/dates, building one master view
     4. Analysis       - the queries behind every chart/KPI on the dashboard
   ============================================================================ */

-- ============================================================================
-- 1. SCHEMA
-- ============================================================================

DROP TABLE IF EXISTS dbo.Sponsor_Audience;
DROP TABLE IF EXISTS dbo.Sponsor_Contacted;
DROP TABLE IF EXISTS dbo.Sponsor_Response;
DROP TABLE IF EXISTS dbo.Sponsor_Demographics;
DROP TABLE IF EXISTS dbo.Sponsor_Portal;
DROP TABLE IF EXISTS dbo.Sponsor_ChildLetter;

-- Who was selected for the campaign, which segment/stream, and what dollar
-- amount they were asked for (the "dollar handle" ask)
CREATE TABLE dbo.Sponsor_Audience (
    SupporterID                INT             NOT NULL,
    JobNumber                  VARCHAR(10)     NOT NULL,   -- campaign wave id
    Phase_Name                 VARCHAR(20)     NOT NULL,   -- 'Offline Main' / 'Online Main'
    Campaign_Type               VARCHAR(20)     NOT NULL,   -- 'Birthday' / 'Education' / 'Christmas'
    Dollar_Handle_Amount       DECIMAL(8,2)    NULL,        -- basis used to calc the ask
    Ask_Amount                  DECIMAL(8,2)    NULL,        -- $ actually asked for
    New_To_Program_Flag        CHAR(1)         NULL,        -- Y/N
    Non_Respondent_Flag        CHAR(1)         NULL,        -- Y/N (never responded historically)
    Warmth_Segment              VARCHAR(40)     NULL,        -- e.g. '01 - Mid to High (Very Hot)'
    Value_Segment                VARCHAR(40)     NULL         -- broad donor value band
);

-- Every touchpoint sent/logged as part of the journey (DM, EDM1/2/3, SMS)
CREATE TABLE dbo.Sponsor_Contacted (
    Contact_Event_Key          BIGINT          NOT NULL,
    JobNumber                  VARCHAR(10)     NOT NULL,
    SupporterID                INT             NOT NULL,
    Activity_Name               VARCHAR(30)     NOT NULL,   -- 'DM','EDM1','EDM2','EDM3A','EDM3B','SMS'
    Phase_Name                 VARCHAR(20)     NOT NULL,   -- 'Offline Main' / 'Online Main'
    Event_Date                  DATE            NOT NULL,
    Interaction_Category        VARCHAR(30)     NULL         -- 'Outbound Campaign','Open','Click'
);

-- Every gift/response received against a campaign
CREATE TABLE dbo.Sponsor_Response (
    Commitment_Key               BIGINT          NOT NULL,
    SupporterID                 INT             NOT NULL,
    JobNumber                    VARCHAR(10)     NOT NULL,
    Product_Description          VARCHAR(60)     NOT NULL,   -- 'Birthday Card','Education Appeal',...
    Fulfilment_Date              DATE            NOT NULL,
    Total_Paid                   DECIMAL(8,2)    NOT NULL,
    Inbound_Channel               VARCHAR(20)     NULL         -- 'Web','Coupon','Telephone','Email',...
);

-- Demographics used for segmentation
CREATE TABLE dbo.Sponsor_Demographics (
    SupporterID                 INT             NOT NULL,
    Supporter_Type                VARCHAR(20)     NOT NULL,
    Date_Of_Birth                 DATE            NULL,
    Address_State                 VARCHAR(5)      NULL,
    Address_Country               VARCHAR(30)     NULL,
    Persona_Segment                VARCHAR(40)     NULL,        -- lifestyle/persona classification
    Value_Tier_Description         VARCHAR(40)     NULL          -- in-house value segmentation
);

-- Self-service portal registration & login activity
CREATE TABLE dbo.Sponsor_Portal (
    SupporterID                 INT             NOT NULL,
    Registered_Datetime           DATETIME2       NULL,
    LoggedIn_Datetime              DATETIME2       NULL
);

-- Digital letters exchanged between sponsor and sponsored child
CREATE TABLE dbo.Sponsor_ChildLetter (
    SupporterID                 INT             NOT NULL,
    Sent_Date                     DATETIME2       NOT NULL,
    Sponsor_To_Child_Flag          BIT             NOT NULL,
    Child_To_Sponsor_Flag          BIT             NOT NULL
);

GO

-- ============================================================================
-- 2. SAMPLE DATA (synthetic, illustrative — full analysis was run over ~52K
--    supporters / ~1.9M source rows across the six systems)
-- ============================================================================

INSERT INTO dbo.Sponsor_Audience (SupporterID, JobNumber, Phase_Name, Campaign_Type, Dollar_Handle_Amount, Ask_Amount, New_To_Program_Flag, Non_Respondent_Flag, Warmth_Segment, Value_Segment) VALUES
(10001,'K2201','Offline Main','Birthday', 10.00, 20.00,'N','N','03 - Cost Recovery Only (Warm)','General Population'),
(10002,'K2201','Offline Main','Birthday',  0.00, 20.00,'N','Y','05 - Non-respondents (Very Cold)','General Population'),
(10003,'K2201','Online Main','Birthday', 60.00, 75.00,'N','N','01 - Mid to High (Very Hot)','General Population'),
(10004,'K2201','Online Main','Birthday', 25.00, 35.00,'N','N','02 - Low to Mid (Hot)','General Population'),
(10005,'K2202','Offline Main','Education', 0.00, 20.00,'Y','N','07 - New Supporters','General Population'),
(10006,'K2202','Offline Main','Education',10.00, 20.00,'N','N','03 - Cost Recovery Only (Warm)','Mid Value'),
(10007,'K2202','Online Main','Education',120.00,150.00,'N','N','01 - Mid to High (Very Hot)','High Value'),
(10008,'K2203','Offline Main','Christmas', 0.00, 20.00,'N','Y','04 - Returned Card Only (Cold)','General Population'),
(10009,'K2203','Online Main','Christmas', 45.00, 60.00,'N','N','02 - Low to Mid (Hot)','Mid Value'),
(10010,'K2203','Offline Main','Christmas', 10.00, 20.00,'N','N','03 - Cost Recovery Only (Warm)','General Population');
-- (…remaining ~51,990 rows loaded from source extracts in the real pipeline)

INSERT INTO dbo.Sponsor_Contacted (Contact_Event_Key, JobNumber, SupporterID, Activity_Name, Phase_Name, Event_Date, Interaction_Category) VALUES
(500001,'K2201',10001,'DM','Offline Main','2024-02-01','Outbound Campaign'),
(500002,'K2201',10001,'EDM1','Offline Main','2024-02-15','Outbound Campaign'),
(500003,'K2201',10002,'DM','Offline Main','2024-02-01','Outbound Campaign'),
(500004,'K2201',10002,'EDM1','Offline Main','2024-02-15','Outbound Campaign'),
(500005,'K2201',10002,'EDM2','Offline Main','2024-02-22','Outbound Campaign'),
(500006,'K2201',10002,'SMS','Offline Main','2024-03-01','Outbound Campaign'),
(500007,'K2201',10003,'EDM1','Online Main','2024-02-01','Outbound Campaign'),
(500008,'K2201',10004,'EDM1','Online Main','2024-02-01','Outbound Campaign'),
(500009,'K2201',10004,'EDM2','Online Main','2024-02-08','Outbound Campaign'),
(500010,'K2201',10004,'EDM3A','Online Main','2024-02-15','Outbound Campaign');
-- (…remaining touchpoint rows loaded from the Echo interaction log in the real pipeline)

INSERT INTO dbo.Sponsor_Response (Commitment_Key, SupporterID, JobNumber, Product_Description, Fulfilment_Date, Total_Paid, Inbound_Channel) VALUES
(9000001,10001,'K2201','Sponsor Birthday Card','2024-02-20',20.00,'Web'),
(9000002,10004,'K2201','Sponsor Birthday Card','2024-02-18',35.00,'Web'),
(9000003,10006,'K2202','Education Appeal','2024-03-30',20.00,'Coupon'),
(9000004,10007,'K2202','Education Appeal','2024-03-10',150.00,'Web'),
(9000005,10009,'K2203','Christmas Card','2024-12-05',60.00,'Web'),
(9000006,10010,'K2203','Christmas Card','2024-12-12',20.00,'Coupon');
-- (…remaining gift rows loaded from the payments platform in the real pipeline)

INSERT INTO dbo.Sponsor_Demographics (SupporterID, Supporter_Type, Date_Of_Birth, Address_State, Address_Country, Persona_Segment, Value_Tier_Description) VALUES
(10001,'Person','1968-04-12','NSW','AUSTRALIA','Frugal Living','Segment 2'),
(10002,'Person','1955-11-02','VIC','AUSTRALIA','Domestic Bliss','Segment 5'),
(10003,'Person','1972-06-30','QLD','AUSTRALIA','Healthy Wealthy & Wise','Segment 5'),
(10004,'Person','1980-01-19','WA','AUSTRALIA','Home Entertainment','Segment 2'),
(10005,'Person','1990-09-08','NSW','AUSTRALIA','Unmapped','Segment 7'),
(10006,'Family','1975-03-14','NSW','AUSTRALIA','Frugal Living','Segment 2'),
(10007,'Person','1962-12-25','VIC','AUSTRALIA','Healthy Wealthy & Wise','Segment 5'),
(10008,'Person','1948-07-04','SA','AUSTRALIA','Unmapped','Segment 7'),
(10009,'Person','1985-05-23','QLD','AUSTRALIA','Domestic Bliss','Segment 5'),
(10010,'Person','1958-10-11','NSW','AUSTRALIA','Frugal Living','Segment 2');

INSERT INTO dbo.Sponsor_Portal (SupporterID, Registered_Datetime, LoggedIn_Datetime) VALUES
(10001,'2021-07-08 15:35:49','2024-01-20 09:12:00'),
(10004,'2019-07-11 12:03:03','2024-02-02 18:40:00'),
(10007,'2019-04-19 18:10:49','2024-03-01 08:15:00');
-- portal registration is optional, so most supporters have no row here

INSERT INTO dbo.Sponsor_ChildLetter (SupporterID, Sent_Date, Sponsor_To_Child_Flag, Child_To_Sponsor_Flag) VALUES
(10001,'2024-01-15 16:25:41',1,0),
(10001,'2024-02-10 10:41:33',0,1),
(10007,'2024-02-06 02:55:31',1,0);

GO

-- ============================================================================
-- 3. DATA CLEANING & MASTER DATASET
--    Consolidates all 6 sources into one validated, analysis-ready view.
--    Standardises inconsistent flags (Y/N/blank), casts date formats, and
--    resolves supporters that exist in some but not all source systems.
-- ============================================================================

CREATE OR ALTER VIEW dbo.vw_Bounceback_Master AS
WITH cleaned_audience AS (
    SELECT
        SupporterID,
        JobNumber,
        Phase_Name,
        CASE WHEN Phase_Name LIKE 'Online%' THEN 'Online' ELSE 'Offline' END AS Stream,
        Campaign_Type,
        ISNULL(Ask_Amount, 0)                                   AS Ask_Amount,
        ISNULL(Dollar_Handle_Amount, 0)                         AS Dollar_Handle_Amount,
        CASE WHEN UPPER(ISNULL(New_To_Program_Flag,'N')) = 'Y' THEN 1 ELSE 0 END AS New_To_Program,
        CASE WHEN UPPER(ISNULL(Non_Respondent_Flag,'N')) = 'Y' THEN 1 ELSE 0 END AS Was_Non_Respondent,
        Warmth_Segment,
        ISNULL(Value_Segment, 'Unclassified')                   AS Value_Segment
    FROM dbo.Sponsor_Audience
),
first_contact AS (
    SELECT SupporterID, JobNumber, MIN(Event_Date) AS First_Contact_Date
    FROM dbo.Sponsor_Contacted
    GROUP BY SupporterID, JobNumber
),
touch_count AS (
    SELECT SupporterID, JobNumber, COUNT(*) AS Touches_Sent
    FROM dbo.Sponsor_Contacted
    GROUP BY SupporterID, JobNumber
),
gift AS (
    SELECT
        SupporterID, JobNumber,
        MIN(Fulfilment_Date) AS Response_Date,
        SUM(Total_Paid)      AS Gift_Amount,
        MIN(Inbound_Channel)  AS Inbound_Channel
    FROM dbo.Sponsor_Response
    GROUP BY SupporterID, JobNumber
),
portal AS (
    SELECT SupporterID,
           CASE WHEN MAX(Registered_Datetime) IS NOT NULL THEN 1 ELSE 0 END AS Portal_Registered,
           CASE WHEN MAX(LoggedIn_Datetime) IS NOT NULL THEN 1 ELSE 0 END AS Portal_Active
    FROM dbo.Sponsor_Portal
    GROUP BY SupporterID
),
eletter AS (
    SELECT SupporterID,
           CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END AS eLetter_Engaged
    FROM dbo.Sponsor_ChildLetter
    GROUP BY SupporterID
)
SELECT
    a.SupporterID,
    a.JobNumber,
    a.Stream,
    a.Campaign_Type,
    a.Ask_Amount,
    a.Dollar_Handle_Amount,
    a.New_To_Program,
    a.Was_Non_Respondent,
    a.Warmth_Segment,
    a.Value_Segment,
    d.Supporter_Type,
    d.Address_State,
    d.Persona_Segment,
    d.Value_Tier_Description,
    tc.Touches_Sent,
    fc.First_Contact_Date,
    g.Response_Date,
    g.Gift_Amount,
    g.Inbound_Channel,
    CASE WHEN g.Response_Date IS NOT NULL THEN 1 ELSE 0 END          AS Responded,
    DATEDIFF(DAY, fc.First_Contact_Date, g.Response_Date)             AS Days_To_Response,
    ISNULL(p.Portal_Registered, 0)                                    AS Portal_Registered,
    ISNULL(p.Portal_Active, 0)                                        AS Portal_Active,
    ISNULL(e.eLetter_Engaged, 0)                                      AS eLetter_Engaged
FROM cleaned_audience a
LEFT JOIN dbo.Sponsor_Demographics d ON d.SupporterID = a.SupporterID
LEFT JOIN first_contact fc           ON fc.SupporterID = a.SupporterID AND fc.JobNumber = a.JobNumber
LEFT JOIN touch_count tc             ON tc.SupporterID = a.SupporterID AND tc.JobNumber = a.JobNumber
LEFT JOIN gift g                     ON g.SupporterID = a.SupporterID  AND g.JobNumber = a.JobNumber
LEFT JOIN portal p                   ON p.SupporterID = a.SupporterID
LEFT JOIN eletter e                  ON e.SupporterID = a.SupporterID;

GO

-- ============================================================================
-- 4. ANALYSIS QUERIES — these power the KPI cards and charts on the dashboard
-- ============================================================================

-- 4.1  Headline KPIs: reach, response rate, revenue, average gift vs ask
SELECT
    COUNT(*)                                            AS Supporters_Targeted,
    SUM(Responded)                                       AS Total_Responses,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))   AS Response_Rate_Pct,
    SUM(Gift_Amount)                                     AS Total_Revenue,
    CAST(AVG(NULLIF(Gift_Amount,0)) AS DECIMAL(8,2))          AS Avg_Gift,
    CAST(AVG(Ask_Amount) AS DECIMAL(8,2))                     AS Avg_Ask
FROM dbo.vw_Bounceback_Master;

-- 4.2  Online vs Offline stream comparison
SELECT
    Stream,
    COUNT(*)                                             AS Supporters_Targeted,
    SUM(Responded)                                        AS Total_Responses,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))   AS Response_Rate_Pct,
    SUM(Gift_Amount)                                      AS Total_Revenue,
    CAST(AVG(NULLIF(Gift_Amount,0)) AS DECIMAL(8,2))           AS Avg_Gift,
    CAST(AVG(NULLIF(Days_To_Response,0)) AS DECIMAL(5,1))      AS Avg_Days_To_Response
FROM dbo.vw_Bounceback_Master
GROUP BY Stream;

-- 4.3  Journey funnel — response contribution by touchpoint (offline)
SELECT
    c.Activity_Name,
    COUNT(DISTINCT c.SupporterID)                                  AS Supporters_Sent,
    COUNT(DISTINCT CASE WHEN r.SupporterID IS NOT NULL
                         THEN c.SupporterID END)                    AS Responded_After_This_Touch
FROM dbo.Sponsor_Contacted c
LEFT JOIN dbo.Sponsor_Response r
       ON r.SupporterID = c.SupporterID AND r.JobNumber = c.JobNumber
WHERE c.Phase_Name = 'Offline Main'
GROUP BY c.Activity_Name;

-- 4.4  Dollar-handle ask performance — which ask tier drives the most revenue
SELECT
    CASE
        WHEN Ask_Amount <= 20 THEN 'Ask A ($20-ish)'
        WHEN Ask_Amount <= 40 THEN 'Ask B ($35-ish)'
        ELSE 'Ask C ($45+)'
    END                                                    AS Ask_Tier,
    COUNT(*)                                               AS Supporters_Asked,
    SUM(Responded)                                          AS Responses,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))    AS Response_Rate_Pct,
    CAST(AVG(NULLIF(Gift_Amount,0)) AS DECIMAL(8,2))            AS Avg_Realised_Gift,
    SUM(Gift_Amount)                                        AS Total_Revenue
FROM dbo.vw_Bounceback_Master
GROUP BY CASE
        WHEN Ask_Amount <= 20 THEN 'Ask A ($20-ish)'
        WHEN Ask_Amount <= 40 THEN 'Ask B ($35-ish)'
        ELSE 'Ask C ($45+)'
    END;

-- 4.5  Segment (warmth) performance
SELECT
    Warmth_Segment,
    COUNT(*)                                                AS Supporters_Targeted,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))     AS Response_Rate_Pct,
    SUM(Gift_Amount)                                         AS Total_Revenue
FROM dbo.vw_Bounceback_Master
GROUP BY Warmth_Segment
ORDER BY Response_Rate_Pct DESC;

-- 4.6  Portal & eLetter engagement uplift on response rate
SELECT
    'Portal Registered'                                   AS Engagement_Type,
    Portal_Registered                                      AS Engaged_Flag,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))    AS Response_Rate_Pct
FROM dbo.vw_Bounceback_Master
GROUP BY Portal_Registered
UNION ALL
SELECT
    'eLetter Engaged',
    eLetter_Engaged,
    CAST(100.0 * SUM(Responded) / COUNT(*) AS DECIMAL(5,1))
FROM dbo.vw_Bounceback_Master
GROUP BY eLetter_Engaged;

-- 4.7  Simple cost-per-response / cost-benefit view
--      (illustrative unit costs — DM print+postage vs near-zero email cost)
WITH costed AS (
    SELECT
        Stream,
        COUNT(*)                                   AS Supporters_Targeted,
        SUM(Responded)                              AS Responses,
        SUM(Gift_Amount)                            AS Revenue,
        CASE WHEN Stream = 'Offline' THEN COUNT(*) * 0.85 + SUM(Responded) * 0.0
             ELSE COUNT(*) * 0.02 END                AS Estimated_Comm_Cost
    FROM dbo.vw_Bounceback_Master
    GROUP BY Stream
)
SELECT
    Stream,
    Supporters_Targeted,
    Responses,
    Revenue,
    CAST(Estimated_Comm_Cost AS DECIMAL(10,2))                       AS Estimated_Comm_Cost,
    CAST(Estimated_Comm_Cost / NULLIF(Responses,0) AS DECIMAL(8,2))      AS Cost_Per_Response,
    CAST((Revenue - Estimated_Comm_Cost) / NULLIF(Estimated_Comm_Cost,0) AS DECIMAL(8,2)) AS ROI_Multiple
FROM costed;

-- 4.8  Monthly revenue trend (used for the trend line on the dashboard)
SELECT
    FORMAT(Fulfilment_Date, 'yyyy-MM')   AS Response_Month,
    COUNT(*)                              AS Gift_Count,
    SUM(Total_Paid)                       AS Revenue
FROM dbo.Sponsor_Response
GROUP BY FORMAT(Fulfilment_Date, 'yyyy-MM')
ORDER BY Response_Month;

/* ============================================================================
   NOTE ON THE ORIGINAL PROJECT
   ----------------------------------------------------------------------------
   In the live engagement, steps 3-4 above were run against ~1.9M rows pulled
   from six live CRM extracts. Flag standardisation additionally handled
   blank/NULL variants seen in production (e.g. NON_RESPONDENT_FLAG containing
   '', 'N', 'Y'), and a Python notebook (pandas + scipy) picked up from the
   cleaned SQL export to run t-tests / chi-square / ANOVA on ask-tier and
   segment performance to confirm which differences were statistically
   significant before being reported to stakeholders.
   ============================================================================ */
