# -*- coding: utf-8 -*-
import pyodbc
import pandas as pd

# ================== CONFIG ==================
SERVER = r"TDRDBSSD1"      # e.g. "myserver" or "myserver\\instance"
DATABASE = "DSS"           # e.g. "DealerDB"
OUTPUT_CSV = r"C:\scripts\syndication_export.csv"

# Use Windows authentication
CONN_STR = (
    f"DRIVER={{ODBC Driver 17 for SQL Server}};"
    f"SERVER={SERVER};"
    f"DATABASE={DATABASE};"
    f"Trusted_Connection=yes;"
)
# ============================================

SQL_QUERY = r"""
WITH PartnerData AS (
    SELECT DISTINCT  p.rowid as RowID__c,
       
        c.CompanyID as CompanyID__c,
        p.IsActive as IsActive__c  ,
        p.SyndicationParentConfigID as SyndicationParentConfigID__c,
        p.PartnerName as PartnerName__c,
        p.LanguageCode as LanguageCode__c,
        p.ExportPath as ExportPath__c ,
        sp.CategoryID as CategoryID__c,
        sr.RegionCode as RegionCode__c,
        p.ExportFrequencyID as ExportFrequencyID__c,
        p.ExportFormatID as ExportFormatID__c,
        p.Type as Type__c,
        p.ExportPhotoID as ExportPhotoID__c,
        p.IsHighRes as IsHighRes__c,
        p.ExportPhotoNameID as ExportPhotoNameID__c,
			spr.ParentCompanyName as ParentCompanyName__c,
spr.LegalCompanyName as LegalCompanyName__c,
spr.IsSignSyndicationAgreement as IsSignSyndicationAgreement__c,
spr.SyndicationDate as SyndicationDate__c,
spr.MaintenanceFee as MaintenanceFee__c,
spr.BusinessContactName as BusinessContactName__c,
spr.BusinessContactEmail as BusinessContactEmail__c,
spr.BusinessContactPhone as BusinessContactPhone__c,
spr.TechnicalContactName as TechnicalContactName__c,
spr.TechnicalContactEmail as TechnicalContactEmail__c,
spr.TechnicalContactPhone as TechnicalContactPhone__c,
cpp.Value AS Source_UUID__c


    FROM 
        SyndicationPartner p
    INNER JOIN 
        SyndicationPartnerCompany c ON c.PartnerID = p.RowID
    INNER JOIN 
        t_company t ON t.co_id = c.CompanyID
	left join CompanyProperty cpp
		on  cpp.CompanyId = t.co_id and  cpp.PropertyCode =  'DHbDealrID'
    LEFT JOIN 
        [dbo].[SyndicationPartnerCategory] sp ON sp.PartnerID = p.RowID
    LEFT JOIN 
        [dbo].[SyndicationPartnerRegion] sr ON sp.PartnerID = p.RowID

	LEFT JOIN 
        [dbo].[SyndicationParentConfig] spr ON spr.[SyndicationParentConfigID] = p.SyndicationParentConfigID


    WHERE 
        t.co_active = 1  and p.IsActive = 1 -- AND companyid = '200411283118706'
)
SELECT 
   pd.RowID__c,
    pd.CompanyID__c,
	pd.Source_UUID__c,
    pd.IsActive__c,
        -- LanguageCode distinct list
    STUFF((
        SELECT DISTINCT ',' + sub.LanguageCode__c
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.LanguageCode__c IS NOT NULL AND sub.LanguageCode__c <> ''
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS LanguageCodeList__c,

    ---- SyndicationParentConfigID distinct list (no leading comma)
    --STUFF((
    --    SELECT DISTINCT '__c,' + CAST(sub.SyndicationParentConfigID AS VARCHAR)
    --    FROM PartnerData sub
    --    WHERE sub.CompanyID = pd.CompanyID
    --      AND sub.SyndicationParentConfigID IS NOT NULL
    --      AND CAST(sub.SyndicationParentConfigID AS VARCHAR) <> ''
    --    FOR XML PATH('')__c, TYPE
    --).value('.'__c, 'NVARCHAR(MAX)')__c, 1__c, 1__c, '') AS SyndicationConfigList__c,

    ---- PartnerName distinct list
    --STUFF((
    --    SELECT DISTINCT '__c,' + sub.PartnerName
    --    FROM PartnerData sub
    --    WHERE sub.CompanyID = pd.CompanyID AND sub.PartnerName IS NOT NULL AND sub.PartnerName <> ''
    --    FOR XML PATH('')__c, TYPE
    --).value('.'__c, 'NVARCHAR(MAX)')__c, 1__c, 1__c, '') AS PartnerNameList__c,

    ---- ExportPath distinct list
    --STUFF((
    --    SELECT DISTINCT '__c,' + sub.ExportPath
    --    FROM PartnerData sub
    --    WHERE sub.CompanyID = pd.CompanyID AND sub.ExportPath IS NOT NULL AND sub.ExportPath <> ''
    --    FOR XML PATH('')__c, TYPE
    --).value('.'__c, 'NVARCHAR(MAX)')__c, 1__c, 1__c, '') AS ExportPathList__c,

	 pd.SyndicationParentConfigID__c,
	 	pd.ParentCompanyName__c,
pd.LegalCompanyName__c,
        pd.PartnerName__c,
		 pd.ExportPath__c,
      

    -- CategoryID distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.CategoryID__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.CategoryID__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS CategoryList__c,

    -- RegionCode distinct list
    STUFF((
        SELECT DISTINCT ',' + sub.RegionCode__c
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.RegionCode__c IS NOT NULL AND sub.RegionCode__c <> ''
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS RegionCodeList__c,

    -- ExportFrequencyID distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.ExportFrequencyID__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.ExportFrequencyID__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS ExportFrequencyIDList__c,

    -- ExportFormatID distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.ExportFormatID__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.ExportFormatID__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS ExportFormatIDList__c,

    -- Type distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.Type__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.Type__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS TypeList__c,

    -- ExportPhotoID distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.ExportPhotoID__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.ExportPhotoID__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS ExportPhotoIDList__c,

    -- IsHighRes distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.IsHighRes__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.IsHighRes__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS IsHighResList__c,

    -- ExportPhotoNameID distinct list
    STUFF((
        SELECT DISTINCT ',' + CAST(sub.ExportPhotoNameID__c AS VARCHAR)
        FROM PartnerData sub
        WHERE sub.CompanyID__c = pd.CompanyID__c AND sub.ExportPhotoNameID__c IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'NVARCHAR(MAX)'), 1, 1, '') AS ExportPhotoNameIDList__c,

	
pd.IsSignSyndicationAgreement__c,
pd.SyndicationDate__c,
pd.MaintenanceFee__c,
pd.BusinessContactName__c,
pd.BusinessContactEmail__c,
pd.BusinessContactPhone__c,
pd.TechnicalContactName__c,
pd.TechnicalContactEmail__c,
pd.TechnicalContactPhone__c


FROM 
    PartnerData pd
GROUP BY 
    pd.rowid__c,
    pd.CompanyID__c,
    pd.IsActive__c,
	 pd.SyndicationParentConfigID__c,
        pd.PartnerName__c,
		 pd.ExportPath__c,
		 pd.ParentCompanyName__c,
pd.LegalCompanyName__c,
pd.IsSignSyndicationAgreement__c,
pd.SyndicationDate__c,
pd.MaintenanceFee__c,
pd.BusinessContactName__c,
pd.BusinessContactEmail__c,
pd.BusinessContactPhone__c,
pd.TechnicalContactName__c,
pd.TechnicalContactEmail__c,
pd.TechnicalContactPhone__c,
pd.Source_UUID__c
"""

def main():
    print("Connecting to SQL Server...")
    conn = pyodbc.connect(CONN_STR)

    print("Running query...")
    df = pd.read_sql(SQL_QUERY, conn)

    conn.close()

    print(f"Rows returned: {len(df)}")

    # ========= OPTION A (Excel-proof CSV) =========
    # Force Excel to display CompanyID as full digits by writing it like: ="2003110000000"
    if "CompanyID__c" in df.columns:
        df["CompanyID__c"] = df["CompanyID__c"].astype(str).map(lambda x: f'="{x}"')
    # =============================================

    print(f"Saving to CSV: {OUTPUT_CSV}")
    df.to_csv(OUTPUT_CSV, index=False, encoding="utf-8")

    print("Export completed successfully.")

if __name__ == "__main__":
    main()
