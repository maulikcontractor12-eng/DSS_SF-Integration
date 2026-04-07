# -*- coding: utf-8 -*-
import re
import unicodedata
import json
import pandas as pd
import os


FILE_1 = r"C:\scripts\dealer_export.csv"
FILE_2 = r"C:\scripts\soql_export.csv"

KEY = "Source_UUID__c"
CONTEXT_COLS = ["CompanyName__c", "CompanyID__c"]

COMPARE_COLS = [
    "EnableCarproof__c",
    "SendNewInventoryToLespac__c",
    "LesPacTransfer__c",
    "LesPacSupportAdStatus__c",
    "OEMFranchise__c",
    "CompanyOEMCertification__c",
    "IcoDealerAlternativeName__c",
    "IcoEnableMasking__c",
    "IcoVehicleOfInterestEnabled__c",
    "IcoVehicleOfInterestMakes__c",
    "IcoVehicleToSellEnabled__c",
    "IcoVehicleToSellMakes__c",
    "IcoBrandCategories__c",
    "IcoNonLocal__c",
    "IcoLeadCountQuota__c",
    "IcoExpansionSearchLeadQuota__c",
    "IcoDistanceMultiplier__c",
    "IcoOhmPref__c",
    "IcoQuestionnaireVersion__c",
    "EtiQuestionnaireVersion__c",
    "IcoEnableTrade__c",
    "IcoTradeinSmsNumber__c",
    "IcoTradeInNewCar__c",
    "IcoTradeInNewCarSms__c",
    "IcoPartnerDealerKey__c",
    "IcoPartnerSmsNumber__c",
    "DwwQuestionnaireVersion__c",
    "EnableNewCarImageLibrary__c",
    "VAutoDealer__c",
    "OEMDealerID__c",
    "OEMDealerID2__c",
    "FCACertificationProgram__c",
    "MarketplaceWebsiteLink__c",
    "DigitalRetailEnabled__c",
    "MotoInsightsDealerId__c",
    "MotoInsightsCName__c",
    "VAutoAlt__c",
    "ReynoldsConfigurations__c",
    "ReynoldsNewVehicleImportStatusCodes__c",
    "ReynoldsUsedVehicleImportStatusCodes__c",
    "LESPAC__c",
    "IcoBuyingCenterEmailDealership__c",
    "IcoGuaranteedTradeContactEmail__c",
    "IcoGuaranteedTradeEmailDealership__c",
    "IcoTradeInNewCarEmail__c",
    "IcoGuaranteedTradeNewCarEmailDealership__c",
    "IcoPartnerDealerWidgetContactEmail__c",
    "IcoPartnerDealerWidgetEmailDealership__c",
    "IcoGuaranteedTradePhone__c",
    "IcoTradeInNewCarPhone__c",
    "IcoPartnerDealerWidgetPhone__c",
    "TextConnect__c",
    "TextConnectValue__c",
    "LesPACFlag__c",
    "LesPACShowroomID__c",
    "LesPACReferenceCode__c",
    "LesPACAlternatePhone__c",
    "LesPACUnlabelledField__c",
    "CarFaxAccountToken__c",
    "OEMCertifiedWebsiteProgram__c",
    "ConvertusWebsite__c",
    "SyncCnvtus__c",
    "Active1Src__c",
    "DHbFldLock__c",
    "UsrMgtProm__c",
    "UsrMgtDesc__c",
    "UsrMgtPric__c",
    "UsrMgtBrnd__c",
    "vAutoField__c",
    "vAutoTOptimizer__c",
    "TadvantageLinkEnableFlag__c",
    "DSSPackage__c",
    "GroupCompanyName__c",
    "Franchises__c",
    "LogoURL__c",
    "co_url__c",
    "NewCarEnabled__c",
    "Dealer_Optin_NewCar__c",
    "CompanyCategory__c",
    "GooglePlaceID__c",
    "GoogleReviewsRating__c",
    "GoogleMapsLinkURL__c",
    "FCADealerUID__c"


]

OUT_VALIDATION_JSON = r"C:\scripts\validation_result_new.json"

_num_re = re.compile(r"^-?\d+(\.\d+)?$")
_ws_re = re.compile(r"\s+", re.UNICODE)

_bool_true = {"true", "t", "yes", "y"}
_bool_false = {"false", "f", "no", "n"}
_null_like = {"null", "none", "nan", "na", "n/a", "<null>"}


def read_csv_safe(path: str) -> pd.DataFrame:
    for enc in ("utf-8", "cp1252", "latin1"):
        try:
            return pd.read_csv(path, dtype=str, encoding=enc).fillna("")
        except UnicodeDecodeError:
            pass
    raise SystemExit(f"Could not read CSV: {path}")


def strip_invisible_unicode(s: str) -> str:
    return "".join(ch for ch in s if not unicodedata.category(ch).startswith("C"))


def normalize_value(x) -> str:
    if x is None:
        return ""
    s = strip_invisible_unicode(str(x))
    s = s.replace("\u00A0", " ")
    s = _ws_re.sub(" ", s).strip()

    if s == "":
        return ""
    sl = s.lower()

    if sl in _null_like:
        return ""

    if _num_re.fullmatch(s):
        try:
            f = float(s)
            return str(int(f)) if f.is_integer() else str(f).rstrip("0").rstrip(".")
        except Exception:
            pass

    if sl in _bool_true:
        return "true"
    if sl in _bool_false:
        return "false"

    return s


def clean_company_id(val) -> str:
    """
    Cleans CompanyID__c coming from the Excel-safe CSV format:
      ="200312571634706"  -> 200312571634706
      '200312571634706    -> 200312571634706
    """
    if val is None:
        return ""
    s = str(val).strip()

    if s.startswith('="') and s.endswith('"'):
        return s[2:-1]

    if s.startswith("'"):
        return s[1:]

    return s


def add_duplicate_rank(df: pd.DataFrame, label: str) -> pd.DataFrame:
    if KEY not in df.columns:
        raise SystemExit(f"Missing key column in {label}: {KEY}")

    df["_key_norm"] = df[KEY].astype(str).fillna("").str.strip()
    df["DuplicateRank"] = df.groupby("_key_norm").cumcount()
    df["_join_key"] = df["_key_norm"] + "||" + df["DuplicateRank"].astype(str)
    return df


def find_sell_id_col(df: pd.DataFrame):
    for c in ["sellId", "SellId", "SellID", "AS24SellId", "AS24_Sell_ID"]:
        if c in df.columns:
            return c
    return None


# -------------------- Load --------------------
df1 = add_duplicate_rank(read_csv_safe(FILE_1), "FILE_1")
df2 = add_duplicate_rank(read_csv_safe(FILE_2), "FILE_2")

# compare only columns present in BOTH
compare_cols = [c for c in COMPARE_COLS if c in df1.columns and c in df2.columns]
if not compare_cols:
    raise SystemExit("None of the requested compare columns exist in both files.")

# ensure context cols exist in both
for c in CONTEXT_COLS:
    if c not in df1.columns:
        df1[c] = ""
    if c not in df2.columns:
        df2[c] = ""

sell_id_col_1 = find_sell_id_col(df1)
sell_id_col_2 = find_sell_id_col(df2)

# -------------------- Compare --------------------
df1i = df1.set_index("_join_key")
df2i = df2.set_index("_join_key")

common = df1i.index.intersection(df2i.index)

left_raw = df1i.loc[common, compare_cols]
right_raw = df2i.loc[common, compare_cols]

left_norm = left_raw.apply(lambda col: col.map(normalize_value))
right_norm = right_raw.apply(lambda col: col.map(normalize_value))

# -------------------- JSON OUTPUT --------------------
validation = []

for jk in common:
    attrs = {}

    for col in compare_cols:
        old_n = left_norm.at[jk, col]
        new_n = right_norm.at[jk, col]

        # SPECIAL RULE: OLD blank AND NEW "false" => treat equal
        if old_n == "" and new_n == "false":
            continue

        if old_n != new_n:
            attrs[col] = {
                "dss": "" if left_raw.at[jk, col] is None else str(left_raw.at[jk, col]),
                "autoForce": "" if right_raw.at[jk, col] is None else str(right_raw.at[jk, col]),
            }

    # Take CompanyID__c and Source_UUID__c from FILE_1 (df1)
       
    entry = {
        "CompanyID__c": clean_company_id(df1i.at[jk, "CompanyID__c"]),
        "Source_UUID__c": "" if df1i.at[jk, KEY] is None else str(df1i.at[jk, KEY]),
        "SellId__c": "" if df1i.at[jk, "SellId__c"] is None else str(df1i.at[jk, "SellId__c"]).strip(),
        "isEqual": len(attrs) == 0,
        "attributes": attrs,
    }

    validation.append(entry)


with open(OUT_VALIDATION_JSON, "w", encoding="utf-8") as f:
    json.dump(validation, f, indent=2, ensure_ascii=False)

print("\nDONE.")
print(f"Validation JSON saved: {OUT_VALIDATION_JSON}")
