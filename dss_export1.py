# -*- coding: utf-8 -*-
import pyodbc
import pandas as pd

# ================== CONFIG ==================
SERVER = r"TDRDBSSD1"      # e.g. "myserver" or "myserver\\instance"
DATABASE = "DSS"           # e.g. "DealerDB"
OUTPUT_CSV = r"C:\scripts\dealer_export.csv"

# Use Windows authentication
CONN_STR = (
    f"DRIVER={{ODBC Driver 17 for SQL Server}};"
    f"SERVER={SERVER};"
    f"DATABASE={DATABASE};"
    f"Trusted_Connection=yes;"
)
# ============================================

SQL_QUERY = r"""
;with cte1 as
(SELECT  DISTINCT
    c.CompanyID
 --   DealerType = x.value('@Value', 'VARCHAR(50)')

FROM dbo.CompanyXml c
CROSS APPLY c.Aspects.nodes('/Aspects/Aspect[@Type="DealerType"]') AS t(x)

WHERE  IsActive = 1 and x.value('@Value', 'VARCHAR(50)') = 0),

cte as(
select distinct t.co_id from cte1
inner join t_company t on t.CompanyIDInt = cte1.CompanyID)

SELECT   distinct c.co_id as CompanyID__c
	,c.co_name as CompanyName__c,
    	attributes.value('(Attributes/Attribute[@Type="EnableCarproof"]/@Value)[1]', 'nvarchar(1000)') AS EnableCarproof__c,
    	attributes.value('(Attributes/Attribute[@Type="SendNewInventoryToLespac"]/@Value)[1]', 'nvarchar(1000)') AS SendNewInventoryToLespac__c,
    	attributes.value('(Attributes/Attribute[@Type="LesPacTransfer"]/@Value)[1]', 'nvarchar(1000)') AS LesPacTransfer__c,
    	attributes.value('(Attributes/Attribute[@Type="LesPacSupportAdStatus"]/@Value)[1]', 'nvarchar(1000)') AS LesPacSupportAdStatus__c,
    	REPLACE(attributes.value('(Attributes/Attribute[@Type="OEMFranchise"]/@Value)[1]', 'nvarchar(1000)'),',',' ') AS OEMFranchise__c,
    	attributes.value('(Attributes/Attribute[@Type="CompanyOEMCertification"]/@Value)[1]', 'nvarchar(1000)') AS CompanyOEMCertification__c,
    	attributes.value('(Attributes/Attribute[@Type="IcoDealerAlternativeName"]/@Value)[1]', 'nvarchar(1000)') AS IcoDealerAlternativeName__c,
    	attributes.value('(Attributes/Attribute[@Type="IcoEnableMasking"]/@Value)[1]', 'nvarchar(100)') AS IcoEnableMasking__c,
    	attributes.value('(Attributes/Attribute[@Type="IcoVehicleOfInterestEnabled"]/@Value)[1]', 'nvarchar(1000)') AS IcoVehicleOfInterestEnabled__c,
    	attributes.value('(Attributes/Attribute[@Type="IcoVehicleOfInterestMakes"]/@Value)[1]', 'nvarchar(1000)') AS IcoVehicleOfInterestMakes__c,
    	attributes.value('(Attributes/Attribute[@Type="IcoVehicleToSellEnabled"]/@Value)[1]', 'nvarchar(1000)') AS IcoVehicleToSellEnabled__c,
	attributes.value('(Attributes/Attribute[@Type="IcoVehicleToSellMakes"]/@Value)[1]', 'nvarchar(1000)') AS IcoVehicleToSellMakes__c,
	attributes.value('(Attributes/Attribute[@Type="IcoBrandCategories"]/@Value)[1]', 'nvarchar(1000)') AS IcoBrandCategories__c,
	attributes.value('(Attributes/Attribute[@Type="IcoNonLocal"]/@Value)[1]', 'nvarchar(1000)') AS IcoNonLocal__c,
	attributes.value('(Attributes/Attribute[@Type="IcoLeadCountQuota"]/@Value)[1]', 'nvarchar(1000)') AS IcoLeadCountQuota__c,
	attributes.value('(Attributes/Attribute[@Type="IcoExpansionSearchLeadQuota"]/@Value)[1]', 'nvarchar(1000)') AS IcoExpansionSearchLeadQuota__c,
	attributes.value('(Attributes/Attribute[@Type="IcoDistanceMultiplier"]/@Value)[1]', 'nvarchar(1000)') AS IcoDistanceMultiplier__c,
	attributes.value('(Attributes/Attribute[@Type="IcoOhmPref"]/@Value)[1]', 'nvarchar(100)') AS IcoOhmPref__c,
	attributes.value('(Attributes/Attribute[@Type="IcoQuestionnaireVersion"]/@Value)[1]', 'nvarchar(1000)') AS IcoQuestionnaireVersion__c,
	attributes.value('(Attributes/Attribute[@Type="EtiQuestionnaireVersion"]/@Value)[1]', 'nvarchar(1000)') AS EtiQuestionnaireVersion__c,
	attributes.value('(Attributes/Attribute[@Type="IcoEnableTrade"]/@Value)[1]', 'nvarchar(1000)') AS IcoEnableTrade__c,
	attributes.value('(Attributes/Attribute[@Type="IcoTradeinSmsNumber"]/@Value)[1]', 'nvarchar(1000)') AS IcoTradeinSmsNumber__c,
	attributes.value('(Attributes/Attribute[@Type="IcoTradeInNewCar"]/@Value)[1]', 'nvarchar(1000)') AS IcoTradeInNewCar__c,
	attributes.value('(Attributes/Attribute[@Type="IcoTradeInNewCarSms"]/@Value)[1]', 'nvarchar(1000)') AS IcoTradeInNewCarSms__c,
	attributes.value('(Attributes/Attribute[@Type="IcoPartnerDealerKey"]/@Value)[1]', 'nvarchar(1000)') AS IcoPartnerDealerKey__c,
	attributes.value('(Attributes/Attribute[@Type="IcoPartnerSmsNumber"]/@Value)[1]', 'nvarchar(1000)') AS IcoPartnerSmsNumber__c,
	attributes.value('(Attributes/Attribute[@Type="DwwQuestionnaireVersion"]/@Value)[1]', 'nvarchar(1000)') AS DwwQuestionnaireVersion__c,
	attributes.value('(Attributes/Attribute[@Type="EnableNewCarImageLibrary"]/@Value)[1]', 'nvarchar(1000)') AS EnableNewCarImageLibrary__c,
	attributes.value('(Attributes/Attribute[@Type="VAutoDealer"]/@Value)[1]', 'nvarchar(1000)') AS VAutoDealer__c,
	attributes.value('(Attributes/Attribute[@Type="OEMDealerID"]/@Value)[1]', 'nvarchar(1000)') AS OEMDealerID__c,

	attributes.value('(Attributes/Attribute[@Type="SecOemDealerID"]/@Value)[1]', 'nvarchar(1000)') AS OEMDealerID2__c,
	attributes.value('(Attributes/Attribute[@Type="FCACertificationProgram"]/@Value)[1]', 'nvarchar(1000)') AS FCACertificationProgram__c,
	attributes.value('(Attributes/Attribute[@Type="MarketplaceWebsiteLink"]/@Value)[1]', 'nvarchar(1000)') AS MarketplaceWebsiteLink__c,
	Aspects.value('(Aspects/Aspect[@Type="DigitalRetailEnabled"]/@Value)[1]', 'nvarchar(1000)') AS DigitalRetailEnabled__c,
	Aspects.value('(Aspects/Aspect[@Type="MotoInsightsDealerId"]/@Value)[1]', 'nvarchar(1000)') AS MotoInsightsDealerId__c,
	Aspects.value('(Aspects/Aspect[@Type="MotoInsightsCName"]/@Value)[1]', 'nvarchar(1000)') AS MotoInsightsCName__c,
	Aspects.value('(Aspects/Aspect[@Type="VAutoAlt"]/@Value)[1]', 'nvarchar(100)') AS VAutoAlt__c,
	Aspects.value('(Aspects/Aspect[@Type="ReynoldsConfigurations"]/@Value)[1]', 'nvarchar(1000)') AS ReynoldsConfigurations__c,
	Aspects.value('(Aspects/Aspect[@Type="ReynoldsNewVehicleImportStatusCodes"]/@Value)[1]', 'nvarchar(1000)') AS ReynoldsNewVehicleImportStatusCodes__c,
	Aspects.value('(Aspects/Aspect[@Type="ReynoldsUsedVehicleImportStatusCodes"]/@Value)[1]', 'nvarchar(1000)') AS ReynoldsUsedVehicleImportStatusCodes__c,	
	c.co_phonelespac AS LESPAC__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoBuyingCenterEmailDealership"]/@Value)[1]', 'nvarchar(1000)') AS IcoBuyingCenterEmailDealership__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoGuaranteedTradeContactEmail"]/@Value)[1]', 'nvarchar(1000)') AS IcoGuaranteedTradeContactEmail__c ,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoGuaranteedTradeEmailDealership"]/@Value)[1]', 'nvarchar(1000)') AS IcoGuaranteedTradeEmailDealership__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoTradeInNewCarEmail"]/@Value)[1]', 'nvarchar(200)') AS IcoTradeInNewCarEmail__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoGuaranteedTradeNewCarEmailDealership"]/@Value)[1]', 'nvarchar(1000)') AS IcoGuaranteedTradeNewCarEmailDealership__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoPartnerDealerWidgetContactEmail"]/@Value)[1]', 'nvarchar(1000)') AS IcoPartnerDealerWidgetContactEmail__c,
	contacts.value('(Contacts/Contact/Emails/Email[@Type="IcoPartnerDealerWidgetEmailDealership"]/@Value)[1]', 'nvarchar(1000)') AS IcoPartnerDealerWidgetEmailDealership__c,
	contacts.value('(Contacts/Contact/Phones/Phone[@Type="IcoGuaranteedTradePhone"]/@Value)[1]', 'nvarchar(1000)') AS IcoGuaranteedTradePhone__c,
	contacts.value('(Contacts/Contact/Phones/Phone[@Type="IcoTradeInNewCarPhone"]/@Value)[1]', 'nvarchar(1000)') AS IcoTradeInNewCarPhone__c,
	contacts.value('(Contacts/Contact/Phones/Phone[@Type="IcoPartnerDealerWidgetPhone"]/@Value)[1]', 'nvarchar(1000)') AS IcoPartnerDealerWidgetPhone__c,
        upsells.value('(Upsells/Upsell[@Type="TextConnect"]/@Type)[1]', 'nvarchar(1000)') AS TextConnect__c,
        upsells.value('(Upsells/Upsell[@Type="TextConnect"]/@Value)[1]', 'nvarchar(1000)') AS TextConnectValue__c,
	sites.value('(Sites/Site[@Name="LesPAC.com"]/@ID)[1]', 'int') AS LesPACFlag__c,
	cs.ShowroomId AS LesPACShowroomID__c ,
	cs.ReferenceCode AS LesPACReferenceCode__c, 
	cs.AlternatePhone AS LesPACAlternatePhone__c,
	cs.AlternateShowroomURL AS LesPACUnlabelledField__c,
	CFA.Value as CarFaxAccountToken__c,
	OEMDefMk.Value as OEMCertifiedWebsiteProgram__c,
	ConvertusW.Value as ConvertusWebsite__c,
	SyncCnvtus.Value as SyncCnvtus__c,
	Active1Src.Value as Active1Src__c,
	REPLACE(DHbFldLock.Value,',',' ') as DHbFldLock__c,
	UsrMgtProm.Value as UsrMgtProm__c,
	UsrMgtDesc.Value as UsrMgtDesc__c,
	UsrMgtPric.Value as UsrMgtPric__c,
	UsrMgtBrnd.Value as UsrMgtBrnd__c,
	CASE WHEN FL.CompanyID IS NOT NULL THEN 1 ELSE 0 END AS  vAutoField__c,
	case when (do.ProductName like '%Tpoti%' OR do.ProductName like '%T-Opti%') THEN 'TOptimizer' ELSE do.ProductName END as vAutoTOptimizer__c,
	dotad.ProductName as TadvantageLinkEnableFlag__c,
	daa.BasePackage as DSSPackage__c,
	c.co_name as GroupCompanyName__c,
	REPLACE(ddi.CompanyMfgPrograms,',',' ') as Franchises__c,
	cpp.Value AS Source_UUID__c,
        s.SellId AS SellId__c,
	clogo.LogoURL AS LogoURL__c,
	c.co_url AS co_url__c,
        newcar.Value as NewCarEnabled__c,
        CASE WHEN daa.NewCarListingOption = 0 THEN 'FALSE' ELSE 'TRUE' END AS Dealer_Optin_NewCar__c,
	CASE 
 	WHEN EXISTS(SELECT 1 FROM dbo.CompanyCategory (NOLOCK) 
 	WHERE CompanyCategory.co_id = c.co_id AND ca_id > 5) 
 	AND NOT EXISTS (SELECT 1 FROM CompanyCategory (NOLOCK) 
 	WHERE CompanyCategory.co_id = c.co_id AND ca_id <= 5) 
 	THEN 'NPV' 
 	WHEN EXISTS(SELECT 1 FROM dbo.CompanyCategory (NOLOCK) 
 	WHERE CompanyCategory.co_id = c.co_id AND ca_id <= 5) 
 	AND NOT EXISTS(SELECT 1 FROM dbo.CompanyCategory (NOLOCK) 
 	WHERE CompanyCategory.co_id = c.co_id AND ca_id > 5) 
 	THEN 'PV' 
 	ELSE 'Mixed' 
 	END AS CompanyCategory__c,
--ca_id AS ca_id__c,
attributes.value('(Attributes/Attribute[@Type="GooglePlaceID"]/@Value)[1]', 'nvarchar(1000)') AS GooglePlaceID__c,
attributes.value('(Attributes/Attribute[@Type="GoogleReviewsRating"]/@Value)[1]', 'nvarchar(1000)') AS GoogleReviewsRating__c,
attributes.value('(Attributes/Attribute[@Type="GoogleMapsLinkURL"]/@Value)[1]', 'nvarchar(1000)') AS GoogleMapsLinkURL__c,
ExtDealrID.Value as FCADealerUID__c


FROM companyxml a WITH (NOLOCK)
inner join t_company c
on a.CompanyID = c.CompanyIDInt
inner join cte on cte.co_id = c.co_id
left join DssCompanyIdToSalesforceSellId s on s.CompanyId = c.co_id
left join CompanyProperty cpp
on  cpp.CompanyId = c.co_id and  cpp.PropertyCode =  'DHbDealrID'

left join CompanySearchSite cs WITH (NOLOCK)
on cs.co_id= c.co_id  and cs.SearchSiteId = 128
left join CompanyProperty CFA
on CFA.CompanyId = c.co_id and CFA.PropertyCode = 'CFAccToken'

left join CompanyProperty OEMDefMk WITH (NOLOCK)
on OEMDefMk.CompanyId = c.co_id and OEMDefMk.PropertyCode = 'OEMDefMk'

left join CompanyProperty ConvertusW WITH (NOLOCK)
on ConvertusW.CompanyId = c.co_id and ConvertusW.PropertyCode = 'ConvertusW'

left join CompanyProperty SyncCnvtus WITH (NOLOCK)
on SyncCnvtus.CompanyId = c.co_id and SyncCnvtus.PropertyCode = 'SyncCnvtus'

left join CompanyProperty Active1Src WITH (NOLOCK)
on Active1Src.CompanyId = c.co_id and Active1Src.PropertyCode = 'Active1Src'


left join CompanyProperty DHbFldLock WITH (NOLOCK)
on DHbFldLock.CompanyId = c.co_id and DHbFldLock.PropertyCode = 'DHbFldLock'

left join CompanyProperty UsrMgtProm WITH (NOLOCK)
on UsrMgtProm.CompanyId = c.co_id and UsrMgtProm.PropertyCode = 'UsrMgtProm'

left join CompanyProperty UsrMgtDesc WITH (NOLOCK)
on UsrMgtDesc.CompanyId = c.co_id and UsrMgtDesc.PropertyCode = 'UsrMgtDesc'

left join CompanyProperty UsrMgtPric WITH (NOLOCK)
on UsrMgtPric.CompanyId = c.co_id and UsrMgtPric.PropertyCode = 'UsrMgtPric'

left join CompanyProperty UsrMgtBrnd WITH (NOLOCK)
on UsrMgtBrnd.CompanyId = c.co_id and UsrMgtBrnd.PropertyCode = 'UsrMgtBrnd'

left join CompanyProperty newcar WITH (NOLOCK)
on newcar.CompanyId = c.co_id and newcar.PropertyCode = 'NewCarOnly'

left join CompanyProperty ExtDealrID WITH (NOLOCK)
on ExtDealrID.CompanyId = c.co_id and ExtDealrID.PropertyCode = 'ExtDealrID'

left join FieldLock fl WITH (NOLOCK)
on fl.CompanyID = c.co_id  and fl.UnlockSource = 'vauto'

left join  DSSOrders do WITH (NOLOCK)
 on do.CompanyID = c.co_id  and productcode = 70129

left join  ( select *,row_number() OVER(partition by CompanyID, ProductStatus Order by ModifiedDate Desc)rk FROM DSSOrders dotad1) dotad
 on dotad.CompanyID = c.co_id and dotad.ProductCode = '70499' and dotad.ProductStatus = 2 and rk = 1

left join DSSAccountInfo daa WITH (NOLOCK)
 on daa.CompanyID = c.co_id 

left join CompanyLink  cl WITH (NOLOCK)
 on cl.ParentID = c.co_id and  cl.type = 8

left join DhubDetailedDealerInfo ddi WITH (NOLOCK)
on ddi.CompanyId = c.co_id 

left join CompanyLogo clogo  WITH (NOLOCK)
on clogo.companyid  = c.co_id and LogoType = 8

left join CompanyCategory ccat  WITH (NOLOCK)
on ccat.co_id = c.co_id

where c.co_active = 1 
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
