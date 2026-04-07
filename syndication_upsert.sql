SET NOCOUNT ON;

--------------------------------------------------------------------------------
-- 0) Folder path
--------------------------------------------------------------------------------
DECLARE @FolderPath     NVARCHAR(4000) = N'C:\scripts\processing\';
DECLARE @FileName       NVARCHAR(4000);
DECLARE @FullFilePath   NVARCHAR(4000);
DECLARE @InputFileName  NVARCHAR(4000);
DECLARE @Json           NVARCHAR(MAX);
DECLARE @Sql            NVARCHAR(MAX);

--------------------------------------------------------------------------------
-- 1) Read actual files from folder
--------------------------------------------------------------------------------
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
-- 2) Master output tables for all files
--------------------------------------------------------------------------------
IF OBJECT_ID('tempdb..#ProcessLog_All') IS NOT NULL DROP TABLE #ProcessLog_All;
CREATE TABLE #ProcessLog_All
(
    LogID           INT IDENTITY(1,1) PRIMARY KEY,
    LogTs           DATETIME2(0) NOT NULL,
    RowID__c        NVARCHAR(100) NULL,
    Source_UUID__c  NVARCHAR(100) NULL,
    CompanyId       NVARCHAR(50)  NULL,
    PartnerID       NVARCHAR(100) NULL,
    ParentConfigID  INT           NULL,
    TableName       SYSNAME       NOT NULL,
    ActionName      NVARCHAR(30)  NOT NULL,
    KeyInfo         NVARCHAR(500) NULL,
    Note            NVARCHAR(4000) NULL,
    FileName        NVARCHAR(4000) NULL
);

IF OBJECT_ID('tempdb..#ErrorLog_All') IS NOT NULL DROP TABLE #ErrorLog_All;
CREATE TABLE #ErrorLog_All
(
    ErrorTs         DATETIME2(0) NOT NULL,
    RowID__c        NVARCHAR(100) NULL,
    Source_UUID__c  NVARCHAR(100) NULL,
    CompanyId       NVARCHAR(50)  NULL,
    StepName        NVARCHAR(100) NOT NULL,
    ErrorText       NVARCHAR(MAX) NOT NULL,
    FileName        NVARCHAR(4000) NULL
);

--------------------------------------------------------------------------------
-- 3) Cursor over actual files in folder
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
        SET @InputFileName = @FileName;
        SET @Json = NULL;

        ------------------------------------------------------------------------
        -- Read current file into @Json
        ------------------------------------------------------------------------
        SET @Sql = N'
            SELECT @JsonOut = BulkColumn
            FROM OPENROWSET
            (
                BULK ''' + REPLACE(@FullFilePath, '''', '''''') + ''',
                SINGLE_CLOB
            ) AS J;';

        EXEC sp_executesql
            @Sql,
            N'@JsonOut NVARCHAR(MAX) OUTPUT',
            @JsonOut = @Json OUTPUT;

        ------------------------------------------------------------------------
        -- Per-file process log tables
        ------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#ProcessLog') IS NOT NULL DROP TABLE #ProcessLog;
        CREATE TABLE #ProcessLog
        (
            LogID           INT IDENTITY(1,1) PRIMARY KEY,
            LogTs           DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
            RowID__c        NVARCHAR(100) NULL,
            Source_UUID__c  NVARCHAR(100) NULL,
            CompanyId       NVARCHAR(50)  NULL,
            PartnerID       NVARCHAR(100) NULL,
            ParentConfigID  INT           NULL,
            TableName       SYSNAME       NOT NULL,
            ActionName      NVARCHAR(30)  NOT NULL,
            KeyInfo         NVARCHAR(500) NULL,
            Note            NVARCHAR(4000) NULL,
            FileName        NVARCHAR(4000) NULL
        );

        IF OBJECT_ID('tempdb..#ErrorLog') IS NOT NULL DROP TABLE #ErrorLog;
        CREATE TABLE #ErrorLog
        (
            ErrorTs         DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
            RowID__c        NVARCHAR(100) NULL,
            Source_UUID__c  NVARCHAR(100) NULL,
            CompanyId       NVARCHAR(50)  NULL,
            StepName        NVARCHAR(100) NOT NULL,
            ErrorText       NVARCHAR(MAX) NOT NULL
        );



     

        ----------------------------------------------------------------------------
        -- 2.3 Allowed attribute keys
        ----------------------------------------------------------------------------
        DECLARE @Allowed TABLE (AttrName SYSNAME);


        INSERT INTO @Allowed(AttrName)
        VALUES
        ('IsActive__c'),
        ('SyndicationParentConfigID__c'),
        ('PartnerName__c'),
        ('LanguageCode__c'),
        ('ExportPath__c'),
        ('CategoryID__c'),
        ('RegionCode__c'),
        ('ExportFrequencyID__c'),
        ('ExportFormatID__c'),
        ('Type__c'),
        ('ExportPhotoID__c'),
        ('IsHighRes__c'),
        ('ExportPhotoNameID__c'),
        ('ParentCompanyName__c'),
        ('LegalCompanyName__c'),
        ('IsSignSyndicationAgreement__c'),
        ('SyndicationDate__c'),
        ('MaintenanceFee__c'),
        ('BusinessContactName__c'),
        ('BusinessContactEmail__c'),
        ('BusinessContactPhone__c'),
        ('TechnicalContactName__c'),
        ('TechnicalContactEmail__c'),
        ('TechnicalContactPhone__c');

        ----------------------------------------------------------------------------
        -- 2.4 Base record payload
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#Records') IS NOT NULL DROP TABLE #Records;

        SELECT
            RecordNo        = ROW_NUMBER() OVER (ORDER BY (SELECT 1)),
            RowID__c        = NULLIF(LTRIM(RTRIM(j.RowID__c)), ''),
            Source_UUID__c  = LOWER(NULLIF(LTRIM(RTRIM(j.Source_UUID__c)), '')) COLLATE DATABASE_DEFAULT,
            DeleteFlag      = ISNULL(j.[delete], 0),
            AttributesJson  = j.attributes
        INTO #Records
        FROM OPENJSON(@Json)
        WITH (
            RowID__c        NVARCHAR(100) '$.RowID__c',
            Source_UUID__c  NVARCHAR(100) '$.Source_UUID__c',
            [delete]        BIT           '$.delete',
            attributes      NVARCHAR(MAX) '$.attributes' AS JSON
        ) j
        WHERE NULLIF(LTRIM(RTRIM(j.RowID__c)), '') IS NOT NULL
       --   AND NULLIF(LTRIM(RTRIM(j.Source_UUID__c)), '') IS NOT NULL;

        ----------------------------------------------------------------------------
        -- 2.5 Explode attributes
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#Attr') IS NOT NULL DROP TABLE #Attr;

        SELECT
            r.RecordNo,
            r.RowID__c,
            r.Source_UUID__c,
            r.DeleteFlag,
            AttrName  = a.[key] COLLATE DATABASE_DEFAULT,
            AttrValue =
                CASE
                    WHEN a.[type] = 5 THEN NULLIF(JSON_VALUE(a.[value], '$.autoForce'), '')
                    ELSE NULLIF(CONVERT(NVARCHAR(MAX), a.[value]), '')
                END
        INTO #Attr
        FROM #Records r
        CROSS APPLY OPENJSON(r.AttributesJson) a
        JOIN @Allowed al
          ON al.AttrName COLLATE DATABASE_DEFAULT = a.[key] COLLATE DATABASE_DEFAULT;

        ----------------------------------------------------------------------------
        -- 2.6 Company resolution
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#Key') IS NOT NULL DROP TABLE #Key;

        SELECT DISTINCT
            r.RecordNo,
            r.RowID__c,
            r.Source_UUID__c,
            CompanyId = TRY_CONVERT(VARCHAR(50), cp.CompanyId),
            r.DeleteFlag
        INTO #Key
        FROM #Records r
        LEFT JOIN dbo.CompanyProperty cp WITH (READUNCOMMITTED)
          ON cp.PropertyCode = 'DHbDealrID'
         AND LOWER(LTRIM(RTRIM(cp.Value))) COLLATE DATABASE_DEFAULT = r.Source_UUID__c COLLATE DATABASE_DEFAULT;

        ----------------------------------------------------------------------------
        -- 2.7 Pivot stage
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#StagePartner') IS NOT NULL DROP TABLE #StagePartner;

        SELECT
            k.RecordNo,
            k.RowID__c,
            k.Source_UUID__c,
            k.CompanyId,
            k.DeleteFlag,
            IsActive__c                   = TRY_CONVERT(BIT, MAX(CASE WHEN a.AttrName='IsActive__c' THEN TRY_CONVERT(TINYINT, a.AttrValue) END)),
            SyndicationParentConfigID__c  = MAX(CASE WHEN s1.SyndicationParentConfigID IS NOT NULL THEN s1.SyndicationParentConfigID WHEN a.AttrName='SyndicationParentConfigID__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            PartnerName__c                = MAX(CASE WHEN a.AttrName='PartnerName__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            LanguageCode__c               = MAX(CASE WHEN a.AttrName='LanguageCode__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            ExportPath__c                 = MAX(CASE WHEN a.AttrName='ExportPath__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            CategoryID__c                 = MAX(CASE WHEN a.AttrName='CategoryID__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            RegionCode__c                 = MAX(CASE WHEN a.AttrName='RegionCode__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            ExportFrequencyID__c          = MAX(CASE WHEN a.AttrName='ExportFrequencyID__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            ExportFormatID__c             = MAX(CASE WHEN a.AttrName='ExportFormatID__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            Type__c                       = MAX(CASE WHEN a.AttrName='Type__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            ExportPhotoID__c              = MAX(CASE WHEN a.AttrName='ExportPhotoID__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            IsHighRes__c                  = TRY_CONVERT(BIT, MAX(CASE WHEN a.AttrName='IsHighRes__c' THEN TRY_CONVERT(TINYINT, a.AttrValue) END)),
            ExportPhotoNameID__c          = MAX(CASE WHEN a.AttrName='ExportPhotoNameID__c' THEN TRY_CONVERT(INT, a.AttrValue) END),
            ParentCompanyName__c          = MAX(CASE WHEN a.AttrName='ParentCompanyName__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            LegalCompanyName__c           = MAX(CASE WHEN a.AttrName='LegalCompanyName__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            IsSignSyndicationAgreement__c = TRY_CONVERT(BIT, MAX(CASE WHEN a.AttrName='IsSignSyndicationAgreement__c' THEN TRY_CONVERT(TINYINT, a.AttrValue) END)),
            SyndicationDate__c            = MAX(CASE WHEN a.AttrName='SyndicationDate__c' THEN TRY_CONVERT(DATETIME, a.AttrValue) END),
            MaintenanceFee__c             = MAX(CASE WHEN a.AttrName='MaintenanceFee__c' THEN TRY_CONVERT(DECIMAL(18,2), a.AttrValue) END),
            BusinessContactName__c        = MAX(CASE WHEN a.AttrName='BusinessContactName__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            BusinessContactEmail__c       = MAX(CASE WHEN a.AttrName='BusinessContactEmail__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            BusinessContactPhone__c       = MAX(CASE WHEN a.AttrName='BusinessContactPhone__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            TechnicalContactName__c       = MAX(CASE WHEN a.AttrName='TechnicalContactName__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            TechnicalContactEmail__c      = MAX(CASE WHEN a.AttrName='TechnicalContactEmail__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END),
            TechnicalContactPhone__c      = MAX(CASE WHEN a.AttrName='TechnicalContactPhone__c' THEN NULLIF(LTRIM(RTRIM(a.AttrValue)), '') END)
        INTO #StagePartner
        FROM #Key k
        LEFT JOIN #Attr a
          ON a.RecordNo = k.RecordNo
        LEFT JOIN dbo.SyndicationPartner s1
          ON s1.RowID = k.RowID__c
        GROUP BY
            k.RecordNo,
            k.RowID__c,
            k.Source_UUID__c,
            k.CompanyId,
            k.DeleteFlag;

        ----------------------------------------------------------------------------
        -- 2.8 Resolve existing partner
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#PartnerMatch') IS NOT NULL DROP TABLE #PartnerMatch;

        ;WITH MatchSet AS
        (
            SELECT
                s.RecordNo,
                MatchedPartnerID = CONVERT(NVARCHAR(100), sp.RowID),
                rn = ROW_NUMBER() OVER
                     (
                        PARTITION BY s.RecordNo
                        ORDER BY CONVERT(NVARCHAR(100), sp.RowID)
                     )
            FROM #StagePartner s
            JOIN dbo.SyndicationPartnerCompany spc WITH (READUNCOMMITTED)
              ON spc.CompanyID = s.CompanyId
            JOIN dbo.SyndicationPartner sp WITH (READUNCOMMITTED)
              ON CONVERT(NVARCHAR(100), sp.RowID) = CONVERT(NVARCHAR(100), spc.PartnerID)
            WHERE CONVERT(NVARCHAR(100), sp.RowID) = s.RowID__c
        )
        SELECT
            RecordNo,
            ExistingPartnerID = MatchedPartnerID
        INTO #PartnerMatch
        FROM MatchSet
        WHERE rn = 1;

        ALTER TABLE #StagePartner ADD ExistingPartnerID NVARCHAR(100) NULL;

        UPDATE s
           SET s.ExistingPartnerID = pm.ExistingPartnerID
        FROM #StagePartner s
        LEFT JOIN #PartnerMatch pm
          ON pm.RecordNo = s.RecordNo;

        ----------------------------------------------------------------------------
        -- 2.9 delete=true log only
        ----------------------------------------------------------------------------
        INSERT INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            s.RowID__c,
            s.Source_UUID__c,
            s.CompanyId,
            s.RowID__c,
            s.SyndicationParentConfigID__c,
            'DELETE_REQUEST',
            'LOG_ONLY',
            CONCAT(
                'RowID__c=', COALESCE(s.RowID__c, 'NULL'),
                '; Source_UUID__c=', COALESCE(s.Source_UUID__c, 'NULL')
            ),
            'delete=true received in JSON. No rows were deleted from any table.',
            @InputFileName
        FROM #StagePartner s
        WHERE s.DeleteFlag = 1;

        ----------------------------------------------------------------------------
        -- 2.10 Upsert SyndicationParentConfig
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#ParentCfgUpsert') IS NOT NULL DROP TABLE #ParentCfgUpsert;

        SELECT DISTINCT
            RowID__c,
            Source_UUID__c,
            CompanyId,
            ParentConfigID = SyndicationParentConfigID__c,
            ParentCompanyName__c,
            LegalCompanyName__c,
            IsSignSyndicationAgreement__c,
            SyndicationDate__c,
            MaintenanceFee__c,
            BusinessContactName__c,
            BusinessContactEmail__c,
            BusinessContactPhone__c,
            TechnicalContactName__c,
            TechnicalContactEmail__c,
            TechnicalContactPhone__c
        INTO #ParentCfgUpsert
        FROM #StagePartner s
        WHERE DeleteFlag = 0;

        UPDATE tgt
           SET tgt.ParentCompanyName          = COALESCE(src.ParentCompanyName__c, tgt.ParentCompanyName),
               tgt.LegalCompanyName           = COALESCE(src.LegalCompanyName__c, tgt.LegalCompanyName),
               tgt.IsSignSyndicationAgreement = COALESCE(src.IsSignSyndicationAgreement__c, tgt.IsSignSyndicationAgreement),
               tgt.SyndicationDate            = COALESCE(src.SyndicationDate__c, tgt.SyndicationDate),
               tgt.MaintenanceFee             = COALESCE(src.MaintenanceFee__c, tgt.MaintenanceFee),
               tgt.BusinessContactName        = COALESCE(src.BusinessContactName__c, tgt.BusinessContactName),
               tgt.BusinessContactEmail       = COALESCE(src.BusinessContactEmail__c, tgt.BusinessContactEmail),
               tgt.BusinessContactPhone       = COALESCE(src.BusinessContactPhone__c, tgt.BusinessContactPhone),
               tgt.TechnicalContactName       = COALESCE(src.TechnicalContactName__c, tgt.TechnicalContactName),
               tgt.TechnicalContactEmail      = COALESCE(src.TechnicalContactEmail__c, tgt.TechnicalContactEmail),
               tgt.TechnicalContactPhone      = COALESCE(src.TechnicalContactPhone__c, tgt.TechnicalContactPhone)
        OUTPUT
            src.RowID__c,
            src.Source_UUID__c,
            src.CompanyId,
            src.RowID__c,
            inserted.SyndicationParentConfigID,
            'dbo.SyndicationParentConfig',
            'UPDATE',
            CONCAT('SyndicationParentConfigID=', inserted.SyndicationParentConfigID),
            'Existing parent config updated.',
            @InputFileName
        INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        FROM dbo.SyndicationParentConfig tgt
        JOIN #ParentCfgUpsert src
          ON src.ParentConfigID = tgt.SyndicationParentConfigID;

        INSERT INTO dbo.SyndicationParentConfig
        (
            ParentCompanyName,
            LegalCompanyName,
            IsSignSyndicationAgreement,
            SyndicationDate,
            MaintenanceFee,
            BusinessContactName,
            BusinessContactEmail,
            BusinessContactPhone,
            TechnicalContactName,
            TechnicalContactEmail,
            TechnicalContactPhone
        )
        SELECT
            src.ParentCompanyName__c,
            src.LegalCompanyName__c,
            src.IsSignSyndicationAgreement__c,
            src.SyndicationDate__c,
            src.MaintenanceFee__c,
            src.BusinessContactName__c,
            src.BusinessContactEmail__c,
            src.BusinessContactPhone__c,
            src.TechnicalContactName__c,
            src.TechnicalContactEmail__c,
            src.TechnicalContactPhone__c
        FROM #ParentCfgUpsert src
        WHERE NOT EXISTS
        (
            SELECT 1
            FROM dbo.SyndicationParentConfig x WITH (READUNCOMMITTED)
            WHERE x.SyndicationParentConfigID = src.ParentConfigID
        )
          AND src.LegalCompanyName__c IS NOT NULL
          AND src.IsSignSyndicationAgreement__c IS NOT NULL
          AND src.BusinessContactName__c IS NOT NULL
          AND src.BusinessContactEmail__c IS NOT NULL
          AND src.TechnicalContactName__c IS NOT NULL
          AND src.TechnicalContactEmail__c IS NOT NULL;

        INSERT INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            src.RowID__c,
            src.Source_UUID__c,
            src.CompanyId,
            'dbo.SyndicationParentConfig',
            'INSERT',
            CONCAT('SyndicationParentConfigID=', src.ParentConfigID),
            'New parent config inserted.',
            @InputFileName
        FROM #ParentCfgUpsert src
        WHERE NOT EXISTS
        (
            SELECT 1
            FROM dbo.SyndicationParentConfig x WITH (READUNCOMMITTED)
            WHERE x.SyndicationParentConfigID = src.ParentConfigID
        )
          AND src.LegalCompanyName__c IS NOT NULL
          AND src.IsSignSyndicationAgreement__c IS NOT NULL
          AND src.BusinessContactName__c IS NOT NULL
          AND src.BusinessContactEmail__c IS NOT NULL
          AND src.TechnicalContactName__c IS NOT NULL
          AND src.TechnicalContactEmail__c IS NOT NULL;

        ----------------------------------------------------------------------------
        -- 2.11 Upsert SyndicationPartner
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#PartnerInsertKey') IS NOT NULL DROP TABLE #PartnerInsertKey;
        CREATE TABLE #PartnerInsertKey
        (
            PartnerID NVARCHAR(100) NOT NULL PRIMARY KEY
        );

        UPDATE tgt
           SET tgt.IsActive                   = COALESCE(src.IsActive__c, tgt.IsActive),
               tgt.SyndicationParentConfigID  = COALESCE(src.SyndicationParentConfigID__c, tgt.SyndicationParentConfigID),
               tgt.PartnerName                = COALESCE(src.PartnerName__c, tgt.PartnerName),
               tgt.LanguageCode               = COALESCE(src.LanguageCode__c, tgt.LanguageCode),
               tgt.ExportPath                 = COALESCE(src.ExportPath__c, tgt.ExportPath),
               tgt.ExportFrequencyID          = COALESCE(src.ExportFrequencyID__c, tgt.ExportFrequencyID),
               tgt.ExportFormatID             = COALESCE(src.ExportFormatID__c, tgt.ExportFormatID),
               tgt.Type                       = COALESCE(src.Type__c, tgt.Type),
               tgt.ExportPhotoID              = COALESCE(src.ExportPhotoID__c, tgt.ExportPhotoID),
               tgt.IsHighRes                  = COALESCE(src.IsHighRes__c, tgt.IsHighRes),
               tgt.ExportPhotoNameID          = COALESCE(src.ExportPhotoNameID__c, tgt.ExportPhotoNameID)
        OUTPUT
            src.RowID__c,
            src.Source_UUID__c,
            src.CompanyId,
            inserted.RowID,
            inserted.SyndicationParentConfigID,
            'dbo.SyndicationPartner',
            'UPDATE',
            CONCAT('PartnerID=', CONVERT(NVARCHAR(100), inserted.RowID)),
            'Existing partner details refreshed.',
            @InputFileName
        INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        FROM dbo.SyndicationPartner tgt
        JOIN #StagePartner src
          ON src.DeleteFlag = 0
         AND src.ExistingPartnerID IS NOT NULL
         AND CONVERT(NVARCHAR(100), tgt.RowID) = src.ExistingPartnerID;

        INSERT INTO dbo.SyndicationPartner
        (
            IsActive,
            SyndicationParentConfigID,
            PartnerName,
            LanguageCode,
            ExportPath,
            ExportFrequencyID,
            ExportFormatID,
            Type,
            ExportPhotoID,
            IsHighRes,
            ExportPhotoNameID
        )
        OUTPUT CONVERT(NVARCHAR(100), inserted.RowID)
        INTO #PartnerInsertKey(PartnerID)
        SELECT
            src.IsActive__c,
            src.SyndicationParentConfigID__c,
            src.PartnerName__c,
            src.LanguageCode__c,
            src.ExportPath__c,
            src.ExportFrequencyID__c,
            src.ExportFormatID__c,
            src.Type__c,
            src.ExportPhotoID__c,
            src.IsHighRes__c,
            src.ExportPhotoNameID__c
        FROM #StagePartner src
        WHERE src.DeleteFlag = 0
          AND src.ExistingPartnerID IS NULL
          AND src.PartnerName__c IS NOT NULL
          AND src.LanguageCode__c IS NOT NULL
          AND src.ExportPath__c IS NOT NULL
          AND src.ExportFrequencyID__c IS NOT NULL
          AND src.ExportFormatID__c IS NOT NULL
          AND src.ExportPhotoID__c IS NOT NULL
          AND src.ExportPhotoNameID__c IS NOT NULL;

        INSERT INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            src.RowID__c,
            src.Source_UUID__c,
            src.CompanyId,
            src.RowID__c,
            src.SyndicationParentConfigID__c,
            'dbo.SyndicationPartner',
            'INSERT',
            CONCAT('PartnerID=', src.RowID__c),
            'New partner inserted.',
            @InputFileName
        FROM #StagePartner src
        JOIN #PartnerInsertKey i
          ON i.PartnerID = src.RowID__c
        WHERE src.DeleteFlag = 0
          AND src.ExistingPartnerID IS NULL;

        UPDATE s
           SET s.ExistingPartnerID = s.RowID__c
        FROM #StagePartner s
        WHERE s.DeleteFlag = 0
          AND s.ExistingPartnerID IS NULL
          AND EXISTS
          (
              SELECT 1
              FROM dbo.SyndicationPartner sp WITH (READUNCOMMITTED)
              WHERE CONVERT(NVARCHAR(100), sp.RowID) = s.RowID__c
          );

        ----------------------------------------------------------------------------
        -- 2.12 Ensure SyndicationPartnerCompany
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#PartnerCompanyInserted') IS NOT NULL DROP TABLE #PartnerCompanyInserted;
        CREATE TABLE #PartnerCompanyInserted
        (
            PartnerID  NVARCHAR(100) NOT NULL,
            CompanyID  NVARCHAR(50)  NOT NULL,
            PRIMARY KEY (PartnerID, CompanyID)
        );

        INSERT INTO dbo.SyndicationPartnerCompany
        (
            CompanyID
        )
        OUTPUT
            CONVERT(NVARCHAR(50), inserted.CompanyID)
        INTO #PartnerCompanyInserted(CompanyID)
        SELECT
            s.CompanyId
        FROM #StagePartner s
        WHERE s.DeleteFlag = 0
          AND s.ExistingPartnerID IS NOT NULL
          AND s.CompanyId IS NOT NULL
          AND NOT EXISTS
          (
              SELECT 1
              FROM dbo.SyndicationPartnerCompany spc WITH (READUNCOMMITTED)
              WHERE CONVERT(NVARCHAR(100), spc.PartnerID) = s.ExistingPartnerID
                AND CONVERT(NVARCHAR(50), spc.CompanyID) = s.CompanyId
          );

        INSERT INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            s.RowID__c,
            s.Source_UUID__c,
            s.CompanyId,
            s.ExistingPartnerID,
            s.SyndicationParentConfigID__c,
            'dbo.SyndicationPartnerCompany',
            'INSERT',
            CONCAT('PartnerID=', s.ExistingPartnerID, '; CompanyID=', s.CompanyId),
            'Partner/company link inserted.',
            @InputFileName
        FROM #StagePartner s
        JOIN #PartnerCompanyInserted i
          ON i.CompanyID = s.CompanyId
        WHERE s.DeleteFlag = 0;

        ----------------------------------------------------------------------------
        -- 2.13 Stage Category
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#StageCategory') IS NOT NULL DROP TABLE #StageCategory;

        SELECT DISTINCT
            s.RecordNo,
            s.RowID__c,
            s.Source_UUID__c,
            s.CompanyId,
            PartnerID = s.ExistingPartnerID,
            CategoryID = TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(v.value)), ''))
        INTO #StageCategory
        FROM #StagePartner s
        CROSS APPLY STRING_SPLIT(ISNULL(s.CategoryID__c, ''), ',') v
        WHERE s.DeleteFlag = 0
          AND s.ExistingPartnerID IS NOT NULL
          AND TRY_CONVERT(INT, NULLIF(LTRIM(RTRIM(v.value)), '')) IS NOT NULL;

        ----------------------------------------------------------------------------
        -- 2.14 Stage Region
        ----------------------------------------------------------------------------
        IF OBJECT_ID('tempdb..#StageRegion') IS NOT NULL DROP TABLE #StageRegion;

        SELECT DISTINCT
            s.RecordNo,
            s.RowID__c,
            s.Source_UUID__c,
            s.CompanyId,
            PartnerID = s.ExistingPartnerID,
            RegionCode = NULLIF(LTRIM(RTRIM(v.value)), '')
        INTO #StageRegion
        FROM #StagePartner s
        CROSS APPLY STRING_SPLIT(ISNULL(s.RegionCode__c, ''), ',') v
        WHERE s.DeleteFlag = 0
          AND s.ExistingPartnerID IS NOT NULL
          AND NULLIF(LTRIM(RTRIM(v.value)), '') IS NOT NULL;

        IF OBJECT_ID('tempdb..#RegionInserted') IS NOT NULL DROP TABLE #RegionInserted;
        CREATE TABLE #RegionInserted
        (
            PartnerID   NVARCHAR(100) NOT NULL,
            RegionCode  NVARCHAR(100) NOT NULL,
            PRIMARY KEY (PartnerID, RegionCode)
        );

        INSERT INTO dbo.SyndicationPartnerRegion
        (
            PartnerID,
            RegionCode
        )
        OUTPUT
            CONVERT(NVARCHAR(100), inserted.PartnerID),
            CONVERT(NVARCHAR(100), inserted.RegionCode)
        INTO #RegionInserted(PartnerID, RegionCode)
        SELECT
            sr.PartnerID,
            sr.RegionCode
        FROM #StageRegion sr
        WHERE NOT EXISTS
        (
            SELECT 1
            FROM dbo.SyndicationPartnerRegion x WITH (READUNCOMMITTED)
            WHERE CONVERT(NVARCHAR(100), x.PartnerID) = sr.PartnerID
              AND CONVERT(NVARCHAR(100), x.RegionCode) = sr.RegionCode
        );

        INSERT INTO #ProcessLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            sr.RowID__c,
            sr.Source_UUID__c,
            sr.CompanyId,
            sr.PartnerID,
            'dbo.SyndicationPartnerRegion',
            'INSERT',
            CONCAT('PartnerID=', sr.PartnerID, '; RegionCode=', sr.RegionCode),
            'Partner/region link inserted.',
            @InputFileName
        FROM #StageRegion sr
        JOIN #RegionInserted i
          ON i.PartnerID = sr.PartnerID
         AND i.RegionCode = sr.RegionCode;

        ----------------------------------------------------------------------------
        -- 2.15 Validation logs
        ----------------------------------------------------------------------------
        INSERT INTO #ErrorLog
        (
            RowID__c,
            Source_UUID__c,
            CompanyId,
            StepName,
            ErrorText
        )
        SELECT
            s.RowID__c,
            s.Source_UUID__c,
            s.CompanyId,
            'VALIDATION',
            'CompanyId could not be resolved from CompanyProperty using Source_UUID__c.'
        FROM #StagePartner s
        WHERE s.CompanyId IS NULL;

        ----------------------------------------------------------------------------
        -- 2.16 Final file-level marker
        ----------------------------------------------------------------------------
              -- Example marker log
        INSERT INTO #ProcessLog
        (
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        VALUES
        (
            N'InputFile',
            N'FILE_PROCESSED',
            @FullFilePath,
            N'JSON file processed successfully.',
            @InputFileName
        );

        -------------------------------------------------------------------
        -- Append file logs into master logs
        -------------------------------------------------------------------
        UPDATE #ProcessLog
        SET FileName = @InputFileName
        WHERE FileName IS NULL;

        INSERT INTO #ProcessLog_All
        (
            LogTs,
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        )
        SELECT
            LogTs,
            RowID__c,
            Source_UUID__c,
            CompanyId,
            PartnerID,
            ParentConfigID,
            TableName,
            ActionName,
            KeyInfo,
            Note,
            FileName
        FROM #ProcessLog;

        INSERT INTO #ErrorLog_All
        (
            ErrorTs,
            RowID__c,
            Source_UUID__c,
            CompanyId,
            StepName,
            ErrorText,
            FileName
        )
        SELECT
            ErrorTs,
            RowID__c,
            Source_UUID__c,
            CompanyId,
            StepName,
            ErrorText,
            @InputFileName
        FROM #ErrorLog;
    END TRY
    BEGIN CATCH
        INSERT INTO #ErrorLog_All
        (
            ErrorTs,
            RowID__c,
            Source_UUID__c,
            CompanyId,
            StepName,
            ErrorText,
            FileName
        )
        VALUES
        (
            SYSUTCDATETIME(),
            NULL,
            NULL,
            NULL,
            N'FILE_PROCESS',
            ERROR_MESSAGE(),
            @FileName
        );
    END CATCH;

    FETCH NEXT FROM JsonFileCursor INTO @FileName, @FullFilePath;
END

CLOSE JsonFileCursor;
DEALLOCATE JsonFileCursor;

-----------------------------------------------------------------------
-- 4) Final output
-----------------------------------------------------------------------
SELECT *
FROM #ProcessLog_All
ORDER BY LogID;

SELECT *
FROM #ErrorLog_All
ORDER BY ErrorTs, FileName;



