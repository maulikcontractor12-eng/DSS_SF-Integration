SET NOCOUNT ON;

--------------------------------------------------------------------------------
-- 0) Read all .json files from folder
--------------------------------------------------------------------------------
DECLARE @FolderPath   NVARCHAR(4000) = N'C:\scripts\dealerprocessing\';
DECLARE @FileName     NVARCHAR(4000);
DECLARE @FullFilePath NVARCHAR(4000);
DECLARE @MainSql      NVARCHAR(MAX);
DECLARE @ExecSql      NVARCHAR(MAX);

IF OBJECT_ID('tempdb..#DirTree') IS NOT NULL DROP TABLE #DirTree;
CREATE TABLE #DirTree
(
    subdirectory NVARCHAR(512),
    depth        INT,
    [file]       BIT
);

IF OBJECT_ID('tempdb..#JsonFiles') IS NOT NULL DROP TABLE #JsonFiles;
CREATE TABLE #JsonFiles
(
    FileName     NVARCHAR(4000) NOT NULL,
    FullFilePath NVARCHAR(4000) NOT NULL
);

INSERT INTO #DirTree(subdirectory, depth, [file])
EXEC master.sys.xp_dirtree @FolderPath, 1, 1;

INSERT INTO #JsonFiles(FileName, FullFilePath)
SELECT
    subdirectory,
    @FolderPath + subdirectory
FROM #DirTree
WHERE [file] = 1
  AND RIGHT(LOWER(subdirectory), 5) = '.json';

--------------------------------------------------------------------------------
-- 1) Consolidated log/error tables for all files
--------------------------------------------------------------------------------
IF OBJECT_ID('tempdb..#AllFileLog') IS NOT NULL DROP TABLE #AllFileLog;
CREATE TABLE #AllFileLog
(
    LogID           INT IDENTITY(1,1) PRIMARY KEY,
    FileName        NVARCHAR(4000) NULL,
    Source_UUID__c  NVARCHAR(100) NULL,
    SellID          NVARCHAR(100) NULL,
    CompanyId       NVARCHAR(100) NULL,
    AttrName        SYSNAME       NOT NULL,
    AttrName2       SYSNAME       NULL,
    AttrValue       NVARCHAR(MAX) NULL,
    Target          NVARCHAR(200) NULL,
    Action          NVARCHAR(30)  NOT NULL,
    Note            NVARCHAR(4000) NULL,
    LogTs           DATETIME2(0)  NOT NULL DEFAULT SYSUTCDATETIME()
);

IF OBJECT_ID('tempdb..#AllFileErrors') IS NOT NULL DROP TABLE #AllFileErrors;
CREATE TABLE #AllFileErrors
(
    ErrorID         INT IDENTITY(1,1) PRIMARY KEY,
    FileName        NVARCHAR(4000) NOT NULL,
    SellID          NVARCHAR(100) NULL,
    Source_UUID__c  NVARCHAR(100) NULL,
    ErrorStep       NVARCHAR(200) NULL,
    ErrorText       NVARCHAR(MAX)  NOT NULL,
    ErrorTs         DATETIME2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

--------------------------------------------------------------------------------
-- 2) Main dynamic processing block
--------------------------------------------------------------------------------
SET @MainSql = N'
DECLARE @json NVARCHAR(MAX) =
(
    SELECT BulkColumn
    FROM OPENROWSET(BULK ''C:\scripts\autoforce.json'', SINGLE_CLOB) AS j
);

-------------------------------------------------------------------------
-- 0) Allowed attribute keys
-------------------------------------------------------------------------
DECLARE @Allowed TABLE (AttrName SYSNAME PRIMARY KEY);

INSERT INTO @Allowed(AttrName)
VALUES
(''EnableCarproof__c''),
(''SendNewInventoryToLespac__c''),
(''LesPacTransfer__c''),
(''LesPacSupportAdStatus__c''),
(''OEMFranchise__c''),
(''CompanyOEMCertification__c''),
(''IcoDealerAlternativeName__c''),
(''IcoEnableMasking__c''),
(''IcoVehicleOfInterestEnabled__c''),
(''IcoVehicleOfInterestMakes__c''),
(''IcoVehicleToSellEnabled__c''),
(''IcoVehicleToSellMakes__c''),
(''IcoBrandCategories__c''),
(''IcoNonLocal__c''),
(''IcoLeadCountQuota__c''),
(''IcoExpansionSearchLeadQuota__c''),
(''IcoDistanceMultiplier__c''),
(''IcoOhmPref__c''),
(''IcoQuestionnaireVersion__c''),
(''EtiQuestionnaireVersion__c''),
(''IcoEnableTrade__c''),
(''IcoTradeinSmsNumber__c''),
(''IcoTradeInNewCar__c''),
(''IcoTradeInNewCarSms__c''),
(''IcoPartnerDealerKey__c''),
(''IcoPartnerSmsNumber__c''),
(''DwwQuestionnaireVersion__c''),
(''EnableNewCarImageLibrary__c''),
(''VAutoDealer__c''),
(''OEMDealerID__c''),
(''OEMDealerID2__c''),
(''FCACertificationProgram__c''),
(''MarketplaceWebsiteLink__c''),
(''DigitalRetailEnabled__c''),
(''MotoInsightsDealerId__c''),
(''MotoInsightsCName__c''),
(''VAutoAlt__c''),
(''ReynoldsConfigurations__c''),
(''ReynoldsNewVehicleImportStatusCodes__c''),
(''ReynoldsUsedVehicleImportStatusCodes__c''),
(''LESPAC__c''),
(''IcoBuyingCenterEmailDealership__c''),
(''IcoGuaranteedTradeContactEmail__c''),
(''IcoGuaranteedTradeEmailDealership__c''),
(''IcoTradeInNewCarEmail__c''),
(''IcoGuaranteedTradeNewCarEmailDealership__c''),
(''IcoPartnerDealerWidgetContactEmail__c''),
(''IcoPartnerDealerWidgetEmailDealership__c''),
(''IcoGuaranteedTradePhone__c''),
(''IcoTradeInNewCarPhone__c''),
(''IcoPartnerDealerWidgetPhone__c''),
(''TextConnect__c''),
(''TextConnectValue__c''),
(''LesPACFlag__c''),
(''LesPACShowroomID__c''),
(''LesPACReferenceCode__c''),
(''LesPACAlternatePhone__c''),
(''LesPACUnlabelledField__c''),
(''CarFaxAccountToken__c''),
(''OEMCertifiedWebsiteProgram__c''),
(''ConvertusWebsite__c''),
(''SyncCnvtus__c''),
(''Active1Src__c''),
(''DHbFldLock__c''),
(''UsrMgtProm__c''),
(''UsrMgtDesc__c''),
(''UsrMgtPric__c''),
(''UsrMgtBrnd__c''),
(''vAutoField__c''),
(''vAutoTOptimizer__c''),
(''TadvantageLinkEnableFlag__c''),
(''DSSPackage__c''),
(''GroupCompanyName__c''),
(''LogoURL''),
(''LogoType''),
(''PhotoLocationServerID''),
(''LogoURL__c''),
(''CompanyLogoType__c''),
(''CompanyLogoPhotoLocationServerID__c''),
(''Franchises__c''),
(''ca_id__c''),
(''NewCarEnabled__c''),
(''Dealer_Optin_NewCar__c''),
(''GoogleReviewsRating__c''),
(''GoogleMapsLinkURL__c''),
(''GooglePlaceID__c''),
(''co_url__c''),
(''FCADealerUID__c'');

-------------------------------------------------------------------------
-- 1) Parse JSON records
--    Includes CompanyID__c from payload
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Records'') IS NOT NULL DROP TABLE #Records;

SELECT
    CompanyIdFromJson = NULLIF(LTRIM(RTRIM(j.CompanyID__c)), '''') COLLATE DATABASE_DEFAULT,
    SellID            = NULLIF(LTRIM(RTRIM(j.SellID)), '''') COLLATE DATABASE_DEFAULT,
    Source_UUID__c    = LOWER(NULLIF(LTRIM(RTRIM(j.Source_UUID__c)), '''')) COLLATE DATABASE_DEFAULT,
    DeleteFlag        = CASE WHEN ISNULL(j.[delete], 0) = 1 THEN CAST(1 AS bit) ELSE CAST(0 AS bit) END,
    AttributesJson    = j.attributes
INTO #Records
FROM OPENJSON(@json)
WITH (
    CompanyID__c   NVARCHAR(100) ''$.CompanyID__c'',
    SellID         NVARCHAR(100) ''$.SellID'',
    Source_UUID__c NVARCHAR(100) ''$.Source_UUID__c'',
    [delete]       BIT           ''$.delete'',
    attributes     NVARCHAR(MAX) ''$.attributes'' AS JSON
) j
WHERE
   NULLIF(LTRIM(RTRIM(j.SellID)), '''') IS NOT NULL;

-------------------------------------------------------------------------
-- 2) Explode attributes
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Attr'') IS NOT NULL DROP TABLE #Attr;

SELECT
    r.Source_UUID__c,
    r.SellID,
    AttrName  = a.[key] COLLATE DATABASE_DEFAULT,
    AttrValue = CASE
                  WHEN a.[type] = 5 THEN NULLIF(JSON_VALUE(a.[value], ''$.autoForce''), '''')
                  ELSE NULLIF(CONVERT(NVARCHAR(MAX), a.[value]), '''')
                END
INTO #Attr
FROM #Records r
CROSS APPLY OPENJSON(r.AttributesJson) a
JOIN @Allowed al
  ON al.AttrName COLLATE DATABASE_DEFAULT = a.[key] COLLATE DATABASE_DEFAULT
WHERE r.AttributesJson IS NOT NULL;

-------------------------------------------------------------------------
-- 3) Resolve CompanyId
--    Priority:
--      1. dbo.DssCompanyIdToSalesforceSellId using SellID
--      2. dbo.CompanyProperty using DHbDealrID + Source_UUID__c
--      3. dbo.t_company.co_id via cp.CompanyId
--      4. CompanyID__c from payload
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Key'') IS NOT NULL DROP TABLE #Key;

SELECT DISTINCT
    r.Source_UUID__c,
    r.SellID,
    ExistCompanyId = COALESCE
    (
        CONVERT(VARCHAR(100), ds.CompanyID),
        CONVERT(VARCHAR(100), cp.CompanyId),
        CONVERT(VARCHAR(100), tc.co_id)
    ),
    CompanyId = CONVERT(VARCHAR(100), r.CompanyIdFromJson),
    r.DeleteFlag
INTO #Key
FROM #Records r
LEFT JOIN dbo.DssCompanyIdToSalesforceSellId ds WITH (READUNCOMMITTED)
  ON LTRIM(RTRIM(CONVERT(NVARCHAR(100), ds.SellID))) COLLATE DATABASE_DEFAULT
   = r.SellID COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.CompanyProperty cp WITH (READUNCOMMITTED)
  ON cp.PropertyCode = ''DHbDealrID''
 AND LOWER(LTRIM(RTRIM(cp.Value))) COLLATE DATABASE_DEFAULT
   = r.Source_UUID__c COLLATE DATABASE_DEFAULT
LEFT JOIN dbo.t_company tc WITH (READUNCOMMITTED)
  ON CONVERT(VARCHAR(100), tc.co_id) = CONVERT(VARCHAR(100), cp.CompanyId);

-------------------------------------------------------------------------
-- 3.1) Validate CompanyId resolution
-------------------------------------------------------------------------
IF EXISTS
(
    SELECT 1
    FROM #Key
    WHERE ExistCompanyId IS NULL
)
BEGIN
    DECLARE @MissingSellID NVARCHAR(100);
    DECLARE @MissingSourceUUID NVARCHAR(100);
	DECLARE @ThrowMsg NVARCHAR(2048);

    SELECT TOP (1)
        @MissingSellID = SellID,
        @MissingSourceUUID = Source_UUID__c
    FROM #Key
    WHERE ExistCompanyId IS NULL;

     SET @ThrowMsg =
        ''CompanyId could not be resolved. SellID=''
        + COALESCE(@MissingSellID, ''NULL'')
        + '' ; Source_UUID__c=''
        + COALESCE(@MissingSourceUUID, ''NULL'');

    THROW 51001, @ThrowMsg, 1;
END;

-------------------------------------------------------------------------
-- 3.2) Conflict detection
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#SellIdConflict'') IS NOT NULL DROP TABLE #SellIdConflict;

SELECT DISTINCT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    ExistingSourceUUID = LOWER(LTRIM(RTRIM(cp.Value))) COLLATE DATABASE_DEFAULT
INTO #SellIdConflict
FROM #Key k
JOIN dbo.CompanyProperty cp WITH (READUNCOMMITTED)
  ON cp.CompanyId = k.CompanyId
 AND cp.PropertyCode = ''DHbDealrID''
WHERE LOWER(LTRIM(RTRIM(cp.Value))) COLLATE DATABASE_DEFAULT
      <> LOWER(LTRIM(RTRIM(k.Source_UUID__c))) COLLATE DATABASE_DEFAULT;

IF EXISTS (SELECT 1 FROM #SellIdConflict)
BEGIN
    DECLARE @ConflictSellID NVARCHAR(100);
    DECLARE @ConflictIncomingSourceUUID NVARCHAR(100);
    DECLARE @ConflictExistingSourceUUID NVARCHAR(100);
	DECLARE @ThrowMsg2 NVARCHAR(2048);

    SELECT TOP (1)
        @ConflictSellID = SellID,
        @ConflictIncomingSourceUUID = Source_UUID__c,
        @ConflictExistingSourceUUID = ExistingSourceUUID
    FROM #SellIdConflict;

    SET @ThrowMsg2 =
        ''SellID conflict detected. SellID=''
        + COALESCE(@ConflictSellID, ''NULL'')
        + '' ; incoming Source_UUID__c=''
        + COALESCE(@ConflictIncomingSourceUUID, ''NULL'')
        + '' ; existing Source_UUID__c=''
        + COALESCE(@ConflictExistingSourceUUID, ''NULL'');

    THROW 51002, @ThrowMsg2, 1;
END;

-------------------------------------------------------------------------
-- 4) Per-file log table
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Log'') IS NOT NULL DROP TABLE #Log;
CREATE TABLE #Log
(
    Source_UUID__c NVARCHAR(100) NULL,
    SellID         NVARCHAR(100) NULL,
    CompanyId      NVARCHAR(100) NULL,
    AttrName       SYSNAME       NOT NULL,
    Target         NVARCHAR(200) NULL,
    Action         NVARCHAR(30)  NOT NULL,
    Note           NVARCHAR(4000) NULL
);

-------------------------------------------------------------------------
-- 4.1) Ensure t_company exists
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#NewCompanySeed'') IS NOT NULL DROP TABLE #NewCompanySeed;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    CompanyName = MAX(CASE WHEN a.AttrName = ''GroupCompanyName__c'' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END)
INTO #NewCompanySeed
FROM #Key k
LEFT JOIN #Attr a
  ON a.SellID = k.SellID
WHERE k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

IF OBJECT_ID(''tempdb..#InsertedCompany'') IS NOT NULL DROP TABLE #InsertedCompany;
CREATE TABLE #InsertedCompany
(
    co_id          VARCHAR(50) NOT NULL PRIMARY KEY,
    Source_UUID__c NVARCHAR(100) NULL,
    SellID         NVARCHAR(100) NULL
);

if exists ( select (1) from #NewCompanySeed WHERE NOT EXISTS
(

    SELECT 1

    FROM dbo.t_company tc WITH (READUNCOMMITTED)

    WHERE tc.co_id = #NewCompanySeed.CompanyId

 ))

begin

INSERT INTO dbo.t_company
(
    co_id,
    co_name,
    co_active,
    co_Insert,
    co_Update,
    LastUpdateDateTime
)
OUTPUT inserted.co_id
INTO #InsertedCompany(co_id)
SELECT
    src.CompanyId,
    src.CompanyName,
    1,
    GETUTCDATE(),
    GETUTCDATE(),
    GETUTCDATE()
FROM #NewCompanySeed src
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.t_company tc WITH (READUNCOMMITTED)
    WHERE tc.co_id = src.CompanyId
)


UPDATE ic	
SET	
    ic.Source_UUID__c = s.Source_UUID__c,
	
    ic.SellID = s.SellID
	
FROM #InsertedCompany ic

JOIN #NewCompanySeed s

  ON s.CompanyId = ic.co_id;

  end

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    ic.Source_UUID__c,
    ic.SellID,
    ic.co_id,
    ''co_id'',
    ''dbo.t_company'',
    ''INSERT'',
    ''Auto-created missing company record in dbo.t_company before downstream upserts.''
FROM #InsertedCompany ic;

-------------------------------------------------------------------------
-- 4.1.1) Add default CompanyProperty rows for newly inserted companies
-------------------------------------------------------------------------


INSERT INTO dbo.CompanyProperty
(
    CompanyId,
    PropertyCode,
    Value
)
SELECT
    ic.co_id,
    v.PropertyCode,
    ''true''
FROM #InsertedCompany ic
CROSS APPLY
(
    VALUES
        (''Sync1Sourc''),
        (''Active1Src'')
) v(PropertyCode)
WHERE NOT EXISTS
(
    SELECT 1
    FROM dbo.CompanyProperty cp WITH (READUNCOMMITTED)
    WHERE cp.CompanyId = ic.co_id
      AND cp.PropertyCode = v.PropertyCode
);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    ic.Source_UUID__c,
    ic.SellID,
    ic.co_id,
    v.PropertyCode,
    ''dbo.CompanyProperty'',
    ''INSERT'',
    ''Auto-created default CompanyProperty row with value=true for newly inserted company.''
FROM #InsertedCompany ic
CROSS APPLY
(
    VALUES
        (''Sync1Sourc''),
        (''Active1Src'')
) v(PropertyCode);

-------------------------------------------------------------------------
-- 4.2) delete=true => log only
-------------------------------------------------------------------------
INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT DISTINCT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    ''delete'',
    ''CompanySearchSite|t_company|DSSAccountInfo|CompanyUpgrade|CompanyLogo|CompanyReview|CompanyCategory|CompanyProperty|BrokerProperty'',
    ''SOFT_DELETE'',
    ''delete=true in payload; skipped all merges/upserts for this company.''
FROM #Key k
WHERE k.DeleteFlag = 1;

-------------------------------------------------------------------------
-- 5) Skipped fields
-------------------------------------------------------------------------
INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    a.AttrName,
    NULL,
    ''SKIPPED'',
    CASE a.AttrName
        WHEN ''vAutoField__c'' THEN ''Derived from FieldLock row existence (no update-only target).''
        WHEN ''vAutoTOptimizer__c'' THEN ''Derived from DSSOrders row presence/ProductName; update-only not reliable.''
        WHEN ''TadvantageLinkEnableFlag__c'' THEN ''Derived from DSSOrders row presence/ProductName; update-only not reliable.''
        WHEN ''LesPACFlag__c'' THEN ''Derived from Sites membership / generated output; update-only not reliable.''
        WHEN ''Franchises__c'' THEN ''Derived via view from t_companyFranchise membership; update-only cannot add/remove.''
        ELSE ''Skipped.''
    END
FROM #Attr a
LEFT JOIN #Key k
  ON k.SellID = a.SellID
WHERE a.AttrName IN
(
    ''vAutoField__c'',
    ''vAutoTOptimizer__c'',
    ''TadvantageLinkEnableFlag__c'',
    ''LesPACFlag__c'',
    ''Franchises__c''
)
  AND ISNULL(k.DeleteFlag, 0) = 0;

-------------------------------------------------------------------------
-- 6) CompanySearchSite UPSERT
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Css'') IS NOT NULL DROP TABLE #Css;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    ShowroomRaw = MAX(CASE WHEN a.AttrName = ''LesPACShowroomID__c''      THEN a.AttrValue END),
    RefCode     = MAX(CASE WHEN a.AttrName = ''LesPACReferenceCode__c''   THEN a.AttrValue END),
    AltPhone    = MAX(CASE WHEN a.AttrName = ''LesPACAlternatePhone__c''  THEN a.AttrValue END),
    AltURL      = MAX(CASE WHEN a.AttrName = ''LesPACUnlabelledField__c'' THEN a.AttrValue END)
INTO #Css
FROM #Attr a
JOIN #Key k
  ON k.SellID = a.SellID
WHERE a.AttrName IN
(
    ''LesPACShowroomID__c'',
    ''LesPACReferenceCode__c'',
    ''LesPACAlternatePhone__c'',
    ''LesPACUnlabelledField__c''
)
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DECLARE @MergeAuditCss TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50) NULL,
    SellID         VARCHAR(100) NULL,
    CompanyId      VARCHAR(50) NOT NULL
);

MERGE dbo.CompanySearchSite AS tgt
USING #Css AS src
  ON tgt.co_id = src.CompanyId	
 AND tgt.SearchSiteId = 128
 
WHEN MATCHED THEN
    UPDATE SET
        tgt.ReferenceCode =
            CASE WHEN ISNULL(tgt.ReferenceCode, '''') <> ISNULL(src.RefCode, '''')
                 THEN src.RefCode ELSE tgt.ReferenceCode END,
        tgt.AlternatePhone =
            CASE WHEN ISNULL(tgt.AlternatePhone, '''') <> ISNULL(src.AltPhone, '''')
                 THEN src.AltPhone ELSE tgt.AlternatePhone END,
        tgt.AlternateShowroomURL =
            CASE WHEN ISNULL(tgt.AlternateShowroomURL, '''') <> ISNULL(src.AltURL, '''')
                 THEN src.AltURL ELSE tgt.AlternateShowroomURL END,
        tgt.ShowroomId =
            CASE WHEN ISNULL(tgt.ShowroomId, -1) <> ISNULL(TRY_CONVERT(INT, src.ShowroomRaw), -1)
                 THEN TRY_CONVERT(INT, src.ShowroomRaw) ELSE tgt.ShowroomId END
WHEN NOT MATCHED BY TARGET THEN
    INSERT (co_id, SearchSiteId, ShowroomId, AlternatePhone, AlternateShowroomURL, ReferenceCode)
    VALUES (src.CompanyId, 128, TRY_CONVERT(INT, src.ShowroomRaw), src.AltPhone, src.AltURL, src.RefCode)
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditCss (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    a.SellID,
    a.CompanyId,
    x.AttrName,
    ''dbo.CompanySearchSite(SearchSiteId=128)'',
    a.MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditCss a
CROSS APPLY
(
    VALUES
    (''LesPACReferenceCode__c''),
    (''LesPACAlternatePhone__c''),
    (''LesPACUnlabelledField__c''),
    (''LesPACShowroomID__c'')
) x(AttrName);

-------------------------------------------------------------------------
-- 7) t_company UPSERT for LESPAC__c
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#lp'') IS NOT NULL DROP TABLE #lp;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    LespacPhone = MAX(NULLIF(LTRIM(RTRIM(a.AttrValue)), ''''))
INTO #lp
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName = ''LESPAC__c''
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DECLARE @MergeAuditTC1 TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.t_company AS tgt
USING #lp AS src
   ON trim(tgt.co_id) = trim(src.CompanyId)
WHEN MATCHED THEN
    UPDATE SET tgt.co_phonelespac = COALESCE(src.LespacPhone, tgt.co_phonelespac)
--WHEN NOT MATCHED BY TARGET THEN
 --   INSERT (co_id, co_phonelespac, co_active, co_Insert, co_Update, LastUpdateDateTime)
 --   VALUES (src.CompanyId, src.LespacPhone, 1, GETUTCDATE(), GETUTCDATE(), GETUTCDATE())
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditTC1 (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    Source_UUID__c,
    SellID,
    CompanyId,
    ''LESPAC__c'',
    ''dbo.t_company'',
    MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditTC1;

-------------------------------------------------------------------------
-- 8) t_company UPSERT for GroupCompanyName__c
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#lp2'') IS NOT NULL DROP TABLE #lp2;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    CompanyName = MAX(NULLIF(LTRIM(RTRIM(a.AttrValue)), ''''))
INTO #lp2
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName = ''GroupCompanyName__c''
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DECLARE @MergeAuditTC2 TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.t_company AS tgt
USING #lp2 AS src

    ON tgt.co_id = src.CompanyId
WHEN MATCHED THEN
    UPDATE SET tgt.co_name = COALESCE(src.CompanyName, tgt.co_name)
--WHEN NOT MATCHED BY TARGET THEN
  --  INSERT (co_id, co_name, co_active, co_Insert, co_Update, LastUpdateDateTime)
  --  VALUES (src.CompanyId, src.CompanyName, 1, GETUTCDATE(), GETUTCDATE(), GETUTCDATE())
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditTC2 (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    Source_UUID__c,
    SellID,
    CompanyId,
    ''GroupCompanyName__c'',
    ''dbo.t_company'',
    MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditTC2;

-------------------------------------------------------------------------
-- 8.1) t_company UPSERT for co_url__c
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#lp2_url'') IS NOT NULL DROP TABLE #lp2_url;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    CompanyUrl = MAX(NULLIF(LTRIM(RTRIM(a.AttrValue)), ''''))
INTO #lp2_url
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName = ''co_url__c''
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DECLARE @MergeAuditTCUrl TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.t_company AS tgt
USING #lp2_url AS src
  ON tgt.co_id = src.CompanyId
WHEN MATCHED THEN
    UPDATE SET tgt.co_url = COALESCE(src.CompanyUrl, tgt.co_url)
--WHEN NOT MATCHED BY TARGET THEN
   -- INSERT (co_id, co_url, co_active, co_Insert, co_Update, LastUpdateDateTime)
  --  VALUES (src.CompanyId, src.CompanyUrl, 1, GETUTCDATE(), GETUTCDATE(), GETUTCDATE())
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditTCUrl (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    Source_UUID__c,
    SellID,
    CompanyId,
    ''co_url__c'',
    ''dbo.t_company'',
    MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditTCUrl;

-------------------------------------------------------------------------
-- 9) DSSAccountInfo UPSERT
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#lp3'') IS NOT NULL DROP TABLE #lp3;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    BasePackage = MAX(CASE WHEN a.AttrName = ''DSSPackage__c'' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END),
    NewCarListingOption = MAX
    (
        CASE
            WHEN a.AttrName IN (''Dealer_Optin_NewCar__c'') THEN
                CASE
                    WHEN UPPER(LTRIM(RTRIM(ISNULL(a.AttrValue, '''')))) IN (''FALSE'', ''0'', ''NO'', ''N'') THEN CAST(0 AS INT)
                    WHEN UPPER(LTRIM(RTRIM(ISNULL(a.AttrValue, '''')))) IN (''TRUE'', ''1'', ''YES'', ''Y'') THEN CAST(1 AS INT)
                    ELSE NULL
                END
        END
    )
INTO #lp3
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName IN (''DSSPackage__c'', ''Dealer_Optin_NewCar__c'')
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DELETE FROM #lp3
WHERE BasePackage IS NULL
  AND NewCarListingOption IS NULL;

DECLARE @MergeAuditDSS TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.DSSAccountInfo AS tgt
USING #lp3 AS src
ON tgt.CompanyID = src.CompanyId
 -- ON EXISTS
    --(
    --    SELECT 1
    --    FROM dbo.DssCompanyIdToSalesforceSellId x WITH (READUNCOMMITTED)
    --    WHERE x.CompanyID = tgt.CompanyID
    --      AND LTRIM(RTRIM(CONVERT(NVARCHAR(100), x.SellID))) COLLATE DATABASE_DEFAULT = src.SellID COLLATE DATABASE_DEFAULT
    --)
WHEN MATCHED THEN
    UPDATE SET
        tgt.BasePackage = COALESCE(src.BasePackage, tgt.BasePackage),
        tgt.NewCarListingOption = COALESCE(src.NewCarListingOption, tgt.NewCarListingOption)
WHEN NOT MATCHED BY TARGET THEN
    INSERT (CompanyID, BasePackage, NewCarListingOption)
    VALUES (src.CompanyId, src.BasePackage, src.NewCarListingOption)
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditDSS (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    a.SellID,
    a.CompanyId,
    x.AttrName,
    ''dbo.DSSAccountInfo'',
    a.MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditDSS a
CROSS APPLY
(
    VALUES
    (''DSSPackage__c''),
    (''Dealer_Optin_NewCar__c'')
) x(AttrName);

-------------------------------------------------------------------------
-- 10) CompanyUpgrade UPSERT
-------------------------------------------------------------------------
DECLARE @TextConnectUpgradeId INT;

SELECT TOP (1)
    @TextConnectUpgradeId = u.UpgradeID
FROM dbo.Upgrade u WITH (READUNCOMMITTED)
WHERE u.FDMClass = ''Upsell''
  AND u.TypedItemName = ''TextConnect'';

IF @TextConnectUpgradeId IS NOT NULL
BEGIN
    IF OBJECT_ID(''tempdb..#lp4'') IS NOT NULL DROP TABLE #lp4;

    SELECT
        k.Source_UUID__c,
        k.SellID,
        k.CompanyId,
        Value = COALESCE(
                    MAX(CASE WHEN a.AttrName = ''TextConnectValue__c'' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END),
                    MAX(CASE WHEN a.AttrName = ''TextConnect__c''      THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END)
                )
    INTO #lp4
    FROM #Key k
    JOIN #Attr a
      ON a.SellID = k.SellID
    WHERE a.AttrName IN (''TextConnect__c'', ''TextConnectValue__c'')
      AND k.DeleteFlag = 0
      AND k.CompanyId IS NOT NULL
    GROUP BY
        k.Source_UUID__c,
        k.SellID,
        k.CompanyId;

    DECLARE @MergeAuditUp TABLE
    (
        MergeAction    NVARCHAR(10),
        Source_UUID__c VARCHAR(50),
        SellID         VARCHAR(100),
        CompanyId      VARCHAR(50)
    );

    MERGE dbo.CompanyUpgrade AS tgt
    USING #lp4 AS src
      ON tgt.UpgradeID = @TextConnectUpgradeId
     AND tgt.CompanyID = src.CompanyId
    WHEN MATCHED AND tgt.Active = 1 THEN
        UPDATE SET tgt.Value = COALESCE(src.Value, tgt.Value)
    WHEN NOT MATCHED BY TARGET THEN
        INSERT (CompanyID, UpgradeID, Active, Value)
        VALUES (src.CompanyId, @TextConnectUpgradeId, 1, src.Value)
    OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
    INTO @MergeAuditUp (MergeAction, Source_UUID__c, SellID, CompanyId);

    INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
    SELECT
        Source_UUID__c,
        SellID,
        CompanyId,
        ''TextConnect'',
        ''dbo.CompanyUpgrade'',
        MergeAction,
        CONVERT(NVARCHAR(30), GETDATE(), 126)
    FROM @MergeAuditUp;
END
ELSE
BEGIN
    INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
    SELECT DISTINCT
        a.Source_UUID__c,
        k.SellID,
        k.CompanyId,
        ''TextConnect'',
        ''dbo.CompanyUpgrade'',
        ''SKIPPED'',
        ''UpgradeID for TextConnect not found.''
    FROM #Attr a
    JOIN #Key k
      ON k.SellID = a.SellID
    WHERE a.AttrName IN (''TextConnect__c'', ''TextConnectValue__c'')
      AND k.DeleteFlag = 0;
END;


-------------------------------------------------------------------------
-- 10.1) CompanyLogo UPSERT
--      Matches on CompanyID and updates existing row(s) for that company.
--      Accepts either raw keys (LogoURL/LogoType/PhotoLocationServerID)
--      or Salesforce-style keys (LogoURL__c/CompanyLogoType__c/CompanyLogoPhotoLocationServerID__c).
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#CompanyLogoSrc'') IS NOT NULL DROP TABLE #CompanyLogoSrc;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    LogoURL = COALESCE(
        MAX(CASE WHEN a.AttrName = ''LogoURL__c'' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END),
        MAX(CASE WHEN a.AttrName = ''LogoURL''            THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''') END)
    ),
    LogoType = COALESCE(
        MAX(CASE WHEN a.AttrName = ''CompanyLogoType__c'' THEN TRY_CONVERT(SMALLINT, NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')) END),
        MAX(CASE WHEN a.AttrName = ''LogoType''          THEN TRY_CONVERT(SMALLINT, NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')) END)
    ),
    PhotoLocationServerID = COALESCE(
        MAX(CASE WHEN a.AttrName = ''CompanyLogoPhotoLocationServerID__c'' THEN TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')) END),
        MAX(CASE WHEN a.AttrName = ''PhotoLocationServerID''               THEN TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')) END)
    )
INTO #CompanyLogoSrc
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName IN
(
    ''LogoURL'',
    ''LogoType'',
    ''PhotoLocationServerID'',
    ''LogoURL__c'',
    ''CompanyLogoType__c'',
    ''CompanyLogoPhotoLocationServerID__c''
)
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DELETE FROM #CompanyLogoSrc
WHERE LogoURL IS NULL;

DECLARE @MergeAuditLogo TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.CompanyLogo AS tgt
USING #CompanyLogoSrc AS src
  ON CONVERT(VARCHAR(50), tgt.CompanyID) = CONVERT(VARCHAR(50), src.CompanyId)
   AND tgt.LogoType = 8
WHEN MATCHED THEN
    UPDATE SET
        tgt.LogoURL = src.LogoURL
    --  where  tgt.LogoType = 8,
       -- tgt.PhotoLocationServerID = src.PhotoLocationServerID
WHEN NOT MATCHED BY TARGET THEN
    INSERT (CompanyID, LogoURL, LogoType)
    VALUES (src.CompanyId, src.LogoURL, COALESCE(src.LogoType, 8))
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditLogo (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    a.SellID,
    a.CompanyId,
    x.AttrName,
    ''dbo.CompanyLogo'',
    a.MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditLogo a
CROSS APPLY
(
    VALUES
    (''LogoURL''),
    (''LogoType'')
    
) x(AttrName);

-------------------------------------------------------------------------
-- 10.1.1) CompanyReview UPSERT
--         Upserts the visible Google review row for the company.
--         JSON inputs:
--           GoogleReviewsRating__c -> ReviewRating
--           GoogleMapsLinkURL__c   -> ReviewLinkURL
--         Derived/output query remains compatible with:
--           ReviewSource = ''Google'' AND IsVisible = 1
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#CompanyReviewSrc'') IS NOT NULL DROP TABLE #CompanyReviewSrc;

SELECT
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    GoogleReviewsRating = MAX(
        CASE
            WHEN a.AttrName = ''GoogleReviewsRating__c''
            THEN TRY_CONVERT(DECIMAL(5,2), NULLIF(LTRIM(RTRIM(a.AttrValue)), ''''))
        END
    ),
    GoogleMapsLinkURL = MAX(
        CASE
            WHEN a.AttrName = ''GoogleMapsLinkURL__c''
            THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')
        END
    )
INTO #CompanyReviewSrc
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName IN
(
    ''GoogleReviewsRating__c'',
    ''GoogleMapsLinkURL__c''
)
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
GROUP BY
    k.Source_UUID__c,
    k.SellID,
    k.CompanyId;

DELETE FROM #CompanyReviewSrc
WHERE GoogleReviewsRating IS NULL
  AND GoogleMapsLinkURL IS NULL;

DECLARE @MergeAuditReview TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50)
);

MERGE dbo.CompanyReview AS tgt
USING #CompanyReviewSrc AS src
  ON CONVERT(VARCHAR(50), tgt.CompanyID) = CONVERT(VARCHAR(50), src.CompanyId)
 AND tgt.ReviewSource = ''Google''
 AND tgt.IsVisible = 1
WHEN MATCHED THEN
    UPDATE SET
        tgt.ReviewRating = COALESCE(src.GoogleReviewsRating, tgt.ReviewRating),
        tgt.ReviewLinkURL = COALESCE(src.GoogleMapsLinkURL, tgt.ReviewLinkURL),
        tgt.LastModification = GETDATE()
WHEN NOT MATCHED BY TARGET THEN
    INSERT
    (
        CompanyID,
        ReviewSource,
        ReviewRating,
        ReviewLinkURL,
        Reviews,
        IsVisible,
        LastModification
    )
    VALUES
    (
        src.CompanyId,
        ''Google'',
        src.GoogleReviewsRating,
        src.GoogleMapsLinkURL,
        NULL,
        1,
        GETDATE()
    )
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId
INTO @MergeAuditReview (MergeAction, Source_UUID__c, SellID, CompanyId);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    a.SellID,
    a.CompanyId,
    x.AttrName,
    ''dbo.CompanyReview(ReviewSource=Google, IsVisible=1)'',
    a.MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAuditReview a
CROSS APPLY
(
    VALUES
    (''GoogleReviewsRating__c''),
    (''GoogleMapsLinkURL__c'')
) x(AttrName);

-------------------------------------------------------------------------
-- 10.2) CompanyCategory UPSERT
--       Matches on (co_id, ca_id). Since the table only contains key columns,
--       an existing match is treated as an UPDATE/refresh for logging purposes.
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#CompanyCategorySrc'') IS NOT NULL DROP TABLE #CompanyCategorySrc;

SELECT DISTINCT
    k.Source_UUID__c,
    k.SellID,
    co_id = k.CompanyId,
    ca_id = TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(a.AttrValue)), ''''))
INTO #CompanyCategorySrc
FROM #Key k
JOIN #Attr a
  ON a.SellID = k.SellID
WHERE a.AttrName = ''ca_id__c''
  AND k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
  AND TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(a.AttrValue)), '''')) IS NOT NULL;

DECLARE @MergeAuditCategory TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50),
    ca_id          INT
);

MERGE dbo.CompanyCategory AS tgt
USING #CompanyCategorySrc AS src
  ON CONVERT(VARCHAR(50), tgt.co_id) = CONVERT(VARCHAR(50), src.co_id)
 AND tgt.ca_id = src.ca_id
WHEN MATCHED THEN
    UPDATE SET
        tgt.co_id = tgt.co_id
WHEN NOT MATCHED BY TARGET THEN
    INSERT (co_id, ca_id)
    VALUES (src.co_id, src.ca_id)
OUTPUT $action, src.Source_UUID__c, src.SellID, src.co_id, src.ca_id
INTO @MergeAuditCategory (MergeAction, Source_UUID__c, SellID, CompanyId, ca_id);

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    a.Source_UUID__c,
    a.SellID,
    a.CompanyId,
    ''ca_id__c'',
    ''dbo.CompanyCategory'',
    CASE WHEN a.MergeAction = ''UPDATE'' THEN ''UPDATE'' ELSE a.MergeAction END,
    CONVERT(NVARCHAR(30), GETDATE(), 126) + '' | ca_id='' + CONVERT(NVARCHAR(20), a.ca_id)
FROM @MergeAuditCategory a;

-------------------------------------------------------------------------
-- 11) Ensure Property rows exist
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#MissingProperty'') IS NOT NULL DROP TABLE #MissingProperty;

;WITH NeededProperty AS
(
    SELECT DISTINCT
        pf.PropertyCode
    FROM #Attr a
    JOIN #Key k
      ON k.SellID = a.SellID
    JOIN dbo.PropertyFDMMapping pf WITH (READUNCOMMITTED)
      ON pf.Active = 1
     AND (pf.Entity = ''Company'' OR pf.Entity IS NULL)
     AND
     (
           pf.TypedItemName COLLATE DATABASE_DEFAULT = a.AttrName COLLATE DATABASE_DEFAULT
        OR pf.TypedItemName COLLATE DATABASE_DEFAULT = REPLACE(a.AttrName, ''__c'', '''') COLLATE DATABASE_DEFAULT
     )
    WHERE k.DeleteFlag = 0
      AND k.CompanyId IS NOT NULL
      AND a.AttrName NOT IN
      (
          ''LesPACShowroomID__c'',
          ''LesPACReferenceCode__c'',
          ''LesPACAlternatePhone__c'',
          ''LesPACUnlabelledField__c'',
          ''LESPAC__c'',
          ''GroupCompanyName__c'',
	      ''OEMFranchise__c'',
          ''DSSPackage__c'',
          ''TextConnect__c'',
          ''TextConnectValue__c'',
          ''LogoURL'',
          ''LogoType'',
          ''PhotoLocationServerID'',
          ''LogoURL__c'',
          ''CompanyLogoType__c'',
          ''CompanyLogoPhotoLocationServerID__c'',
          ''ca_id__c'',
          ''co_url__c'',
          ''GoogleReviewsRating__c'',
          ''GoogleMapsLinkURL__c'',
          ''vAutoField__c'',
          ''vAutoTOptimizer__c'',
          ''TadvantageLinkEnableFlag__c'',
          ''LesPACFlag__c'',
          ''Franchises__c''
      )
),
MissingProperty AS
(
    SELECT
        np.PropertyCode,
        rn = ROW_NUMBER() OVER (ORDER BY np.PropertyCode)
    FROM NeededProperty np
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM dbo.Property p WITH (READUNCOMMITTED)
        WHERE p.PropertyCode = np.PropertyCode
    )
)
SELECT
    PropertyCode = mp.PropertyCode,
    PropertyType = CAST(1 AS SMALLINT),
    PropertyTable = CAST(1 AS INT),
    SequenceNo = ISNULL((SELECT MAX(p.Sequence) FROM dbo.Property p WITH (READUNCOMMITTED)), 0) + mp.rn,
    StatusVal = CAST(1 AS TINYINT),
    IsVisibleVal = CAST(1 AS BIT)
INTO #MissingProperty
FROM MissingProperty mp;

INSERT INTO dbo.Property
(
    PropertyCode,
    PropertyName,
    PropertyType,
    PropertyTable,
    PhraseListName,
    DefaultValue,
    Sequence,
    Status,
    LastUpdateUser,
    LastUpdateDateTime,
    IsVisible
)
SELECT
    mp.PropertyCode,
    NULL,
    mp.PropertyType,
    mp.PropertyTable,
    NULL,
    NULL,
    mp.SequenceNo,
    mp.StatusVal,
    NULL,
    GETUTCDATE(),
    mp.IsVisibleVal
FROM #MissingProperty mp;

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT DISTINCT
    NULL,
    NULL,
    NULL,
    mp.PropertyCode,
    ''dbo.Property'',
    ''INSERT'',
    ''Auto-created missing Property row before downstream property upserts.''
FROM #MissingProperty mp;

-------------------------------------------------------------------------
-- 12) Property-driven UPSERTs
-------------------------------------------------------------------------
IF OBJECT_ID(''tempdb..#Map'') IS NOT NULL DROP TABLE #Map;

SELECT DISTINCT
    a.Source_UUID__c,
    k.SellID,
    k.CompanyId,
    a.AttrName,
    a.AttrValue,
    p.PropertyCode,
    p.PropertyTable
INTO #Map
FROM #Attr a
JOIN #Key k
  ON k.SellID = a.SellID
LEFT JOIN dbo.PropertyFDMMapping pf WITH (READUNCOMMITTED)
  ON pf.Active = 1
 AND (pf.Entity = ''Company'' OR pf.Entity IS NULL)
 AND
 (
       pf.TypedItemName COLLATE DATABASE_DEFAULT = a.AttrName COLLATE DATABASE_DEFAULT
    OR pf.TypedItemName COLLATE DATABASE_DEFAULT = REPLACE(a.AttrName, ''__c'', '''') COLLATE DATABASE_DEFAULT
 )
  left JOIN dbo.Property p WITH (READUNCOMMITTED)
  ON p.PropertyCode = pf.PropertyCode
  left JOIN dbo.CompanyProperty cp1 WITH (READUNCOMMITTED)
  ON cp1.CompanyId = k.CompanyId and cp1.PropertyCode = p.PropertyCode
WHERE k.DeleteFlag = 0
  AND k.CompanyId IS NOT NULL
  AND a.AttrName NOT IN
  (
      ''LesPACShowroomID__c'',
      ''LesPACReferenceCode__c'',
      ''LesPACAlternatePhone__c'',
      ''LesPACUnlabelledField__c'',
      ''LESPAC__c'',
      ''GroupCompanyName__c'',
	  ''OEMFranchise__c'',
      ''DSSPackage__c'',
      ''TextConnect__c'',
      ''TextConnectValue__c'',
      ''LogoURL'',
      ''LogoType'',
      ''PhotoLocationServerID'',
      ''LogoURL__c'',
      ''CompanyLogoType__c'',
      ''CompanyLogoPhotoLocationServerID__c'',
      ''ca_id__c'',
      ''co_url__c'',
      ''GoogleReviewsRating__c'',
      ''GoogleMapsLinkURL__c'',
      ''vAutoField__c'',
      ''vAutoTOptimizer__c'',
      ''TadvantageLinkEnableFlag__c'',
      ''LesPACFlag__c'',
      ''Franchises__c''
  );

DECLARE @MergeAudit5 TABLE
(
    MergeAction    NVARCHAR(10),
    Source_UUID__c VARCHAR(50),
    SellID         VARCHAR(100),
    CompanyId      VARCHAR(50),
    AttrName       VARCHAR(255),
    PropertyCode   VARCHAR(50)
);

MERGE dbo.CompanyProperty AS tgt
USING
(
    SELECT Source_UUID__c, SellID, CompanyId, AttrName, PropertyCode, AttrValue
    FROM #Map
    WHERE PropertyTable = 1
) AS src
   ON tgt.CompanyId = src.CompanyId
 AND tgt.PropertyCode = src.PropertyCode
 --AND EXISTS
 --   (
 --       SELECT 1
 --       FROM dbo.DssCompanyIdToSalesforceSellId x WITH (READUNCOMMITTED)
 --       WHERE x.CompanyID = tgt.CompanyId
 --         AND LTRIM(RTRIM(CONVERT(NVARCHAR(100), x.SellID))) COLLATE DATABASE_DEFAULT = src.SellID COLLATE DATABASE_DEFAULT
 --   )
WHEN MATCHED THEN
    UPDATE SET tgt.Value = src.AttrValue
WHEN NOT MATCHED BY TARGET THEN
    INSERT (CompanyId, PropertyCode, Value)
    VALUES (src.CompanyId, src.PropertyCode, src.AttrValue)
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId, src.AttrName, src.PropertyCode
INTO @MergeAudit5;

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    Source_UUID__c,
    SellID,
    CompanyId,
    AttrName,
    ''dbo.CompanyProperty'',
    MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAudit5;

DELETE FROM @MergeAudit5;

MERGE dbo.BrokerProperty AS tgt
USING
(
    SELECT Source_UUID__c, SellID, CompanyId, AttrName, PropertyCode, AttrValue
    FROM #Map
    WHERE PropertyTable = 9
) AS src
    ON tgt.CompanyId = src.CompanyId
 AND tgt.PropertyCode = src.PropertyCode
 --AND EXISTS
 --   (
 --       SELECT 1
 --       FROM dbo.DssCompanyIdToSalesforceSellId x WITH (READUNCOMMITTED)
 --       WHERE x.CompanyID = tgt.CompanyId
 --         AND LTRIM(RTRIM(CONVERT(NVARCHAR(100), x.SellID))) COLLATE DATABASE_DEFAULT = src.SellID COLLATE DATABASE_DEFAULT
 --   )
WHEN MATCHED THEN
    UPDATE SET tgt.Value = src.AttrValue
WHEN NOT MATCHED BY TARGET THEN
    INSERT (CompanyId, PropertyCode, Value)
    VALUES (src.CompanyId, src.PropertyCode, src.AttrValue)
OUTPUT $action, src.Source_UUID__c, src.SellID, src.CompanyId, src.AttrName, src.PropertyCode
INTO @MergeAudit5;

INSERT INTO #Log(Source_UUID__c, SellID, CompanyId, AttrName, Target, Action, Note)
SELECT
    Source_UUID__c,
    SellID,
    CompanyId,
    AttrName,
    ''dbo.BrokerProperty'',
    MergeAction,
    CONVERT(NVARCHAR(30), GETDATE(), 126)
FROM @MergeAudit5;

DELETE FROM @MergeAudit5;

-------------------------------------------------------------------------
-- Final per-file log view
-------------------------------------------------------------------------
SELECT
    l.Source_UUID__c,
    l.SellID,
    l.CompanyId,
    l.AttrName,
    a.AttrName  AS AttrName2,
    a.AttrValue,
    l.Target,
    l.Action,
    l.Note
FROM #Log l
LEFT JOIN #Attr a
  ON a.SellID = l.SellID
 AND a.AttrName = l.AttrName
ORDER BY l.CompanyId, l.SellID, l.AttrName;
';

--------------------------------------------------------------------------------
-- 3) Process each file in its own transaction
--------------------------------------------------------------------------------
DECLARE JsonFileCursor CURSOR FAST_FORWARD FOR
SELECT FileName, FullFilePath
FROM #JsonFiles
ORDER BY FileName;

OPEN JsonFileCursor;
FETCH NEXT FROM JsonFileCursor INTO @FileName, @FullFilePath;

WHILE @@FETCH_STATUS = 0
BEGIN
    BEGIN TRY
        BEGIN TRAN;

        SET @ExecSql = REPLACE
        (
            @MainSql,
            N'C:\scripts\autoforce.json',
            REPLACE(@FullFilePath, '''', '''''')
        );

        SET @ExecSql = @ExecSql + N'
        INSERT INTO #AllFileLog
        (
            FileName,
            Source_UUID__c,
            SellID,
            CompanyId,
            AttrName,
            AttrName2,
            AttrValue,
            Target,
            Action,
            Note
        )
        SELECT
            @pFileName,
            l.Source_UUID__c,
            l.SellID,
            l.CompanyId,
            l.AttrName,
            a.AttrName,
            a.AttrValue,
            l.Target,
            l.Action,
            l.Note
        FROM #Log l
        LEFT JOIN #Attr a
          ON a.SellID = l.SellID
         AND a.AttrName = l.AttrName;
        ';

        EXEC sp_executesql
            @ExecSql,
            N'@pFileName NVARCHAR(4000)',
            @pFileName = @FileName;

        COMMIT TRAN;
    END TRY
    BEGIN CATCH
        DECLARE @ErrMsg NVARCHAR(MAX);
        DECLARE @ErrStep NVARCHAR(200);
        DECLARE @ErrSellID NVARCHAR(100);
        DECLARE @ErrSourceUUID NVARCHAR(100);

        SET @ErrMsg = ERROR_MESSAGE();
        SET @ErrStep = N'FILE_PROCESS';

        IF @@TRANCOUNT > 0
            ROLLBACK TRAN;

        SET @ErrSellID =
            CASE
                WHEN CHARINDEX('SellID=', @ErrMsg) > 0
                THEN SUBSTRING(
                        @ErrMsg,
                        CHARINDEX('SellID=', @ErrMsg) + 7,
                        CASE
                            WHEN CHARINDEX(';', @ErrMsg + ';', CHARINDEX('SellID=', @ErrMsg) + 7) > 0
                            THEN CHARINDEX(';', @ErrMsg + ';', CHARINDEX('SellID=', @ErrMsg) + 7) - (CHARINDEX('SellID=', @ErrMsg) + 7)
                            ELSE 100
                        END
                     )
                ELSE NULL
            END;

        SET @ErrSourceUUID =
            CASE
                WHEN CHARINDEX('Source_UUID__c=', @ErrMsg) > 0
                THEN SUBSTRING(
                        @ErrMsg,
                        CHARINDEX('Source_UUID__c=', @ErrMsg) + 16,
                        CASE
                            WHEN CHARINDEX(';', @ErrMsg + ';', CHARINDEX('Source_UUID__c=', @ErrMsg) + 16) > 0
                            THEN CHARINDEX(';', @ErrMsg + ';', CHARINDEX('Source_UUID__c=', @ErrMsg) + 16) - (CHARINDEX('Source_UUID__c=', @ErrMsg) + 16)
                            ELSE 100
                        END
                     )
                ELSE NULL
            END;

        INSERT INTO #AllFileErrors
        (
            FileName,
            SellID,
            Source_UUID__c,
            ErrorStep,
            ErrorText
        )
        VALUES
        (
            @FileName,
            @ErrSellID,
            @ErrSourceUUID,
            @ErrStep,
            @ErrMsg
        );
    END CATCH;

    FETCH NEXT FROM JsonFileCursor INTO @FileName, @FullFilePath;
END

CLOSE JsonFileCursor;
DEALLOCATE JsonFileCursor;

--------------------------------------------------------------------------------
-- 4) Final combined output
--------------------------------------------------------------------------------
SELECT *
FROM #AllFileLog
ORDER BY FileName, CompanyId, SellID, Source_UUID__c, AttrName, Target, Action;

SELECT *
FROM #AllFileErrors
ORDER BY ErrorTs, FileName;