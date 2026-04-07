# -*- coding: utf-8 -*-
import re
import unicodedata
import json
import pandas as pd
from datetime import datetime

FILE_1 = r"C:\scripts\syndication_export.csv"          # DSS (left)
FILE_2 = r"C:\scripts\soql_syndication_export.csv"      # AutoForce (right)

# Composite key columns (must exist in BOTH CSVs)
KEY_COLS = ["Source_UUID__c", "RowID__c"]

# ONLY compare these columns (as requested)
COMPARE_COLS = [
    "IsActive__c",
    "SyndicationParentConfigID__c",
    "PartnerName__c",
    "LanguageCode__c",
    "ExportPath__c",
    "CategoryID__c",
    "RegionCode__c",
    "ExportFrequencyID__c",
    "ExportFormatID__c",
    "Type__c",
    "ExportPhotoID__c",
    "IsHighRes__c",
    "ExportPhotoNameID__c",
    "ParentCompanyName__c",
    "LegalCompanyName__c",
    "IsSignSyndicationAgreement__c",
    "SyndicationDate__c",
    "MaintenanceFee__c",
    "BusinessContactName__c",
    "BusinessContactEmail__c",
    "BusinessContactPhone__c",
    "TechnicalContactName__c",
    "TechnicalContactEmail__c",
    "TechnicalContactPhone__c",
]

OUT_VALIDATION_JSON = r"C:\scripts\validation_result_new_syndication.json"

_num_re = re.compile(r"^-?\d+(\.\d+)?([eE][+-]?\d+)?$")
_ws_re = re.compile(r"\s+", re.UNICODE)

# date formats we want to normalize
_date_ymd_re = re.compile(r"^\d{4}-\d{2}-\d{2}$")          # YYYY-MM-DD
_date_dmy_or_mdy_re = re.compile(r"^\d{1,2}/\d{1,2}/\d{4}$")  # DD/MM/YYYY or MM/DD/YYYY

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


def normalize_date(s: str) -> str:
    """
    Normalize dates to YYYY-MM-DD.
    Handles:
      - YYYY-MM-DD (returns as-is)
      - DD/MM/YYYY or MM/DD/YYYY (converts)
    Assumption per your request: input is DD/MM/YYYY (but we fall back safely).
    """
    if not s:
        return ""

    s = s.strip()
    if _date_ymd_re.fullmatch(s):
        return s

    if _date_dmy_or_mdy_re.fullmatch(s):
        # Primary: DD/MM/YYYY as requested
        try:
            dt = datetime.strptime(s, "%d/%m/%Y")
            return dt.strftime("%Y-%m-%d")
        except ValueError:
            pass

        # Fallback: MM/DD/YYYY (if data is actually US style)
        try:
            dt = datetime.strptime(s, "%m/%d/%Y")
            return dt.strftime("%Y-%m-%d")
        except ValueError:
            pass

    return s


def normalize_value(x) -> str:
    """
    Normalizes:
      - null-like -> ""
      - whitespace cleanup
      - dates: "11/05/2018" -> "2018-05-11"
      - numbers: "3497.0" -> "3497"  (also supports scientific notation)
      - booleans -> "true"/"false"
    """
    if x is None:
        return ""
    try:
        if pd.isna(x):
            return ""
    except Exception:
        pass

    s = strip_invisible_unicode(str(x))
    s = s.replace("\u00A0", " ")
    s = _ws_re.sub(" ", s).strip()

    if s == "":
        return ""
    sl = s.lower()

    if sl in _null_like:
        return ""

    # DATE normalize (important: do this BEFORE numeric checks)
    # This will normalize SyndicationDate__c and any other date-like fields
    s_date = normalize_date(s)
    if s_date != s:
        return s_date

    # numeric normalize (including scientific notation)
    if _num_re.fullmatch(s):
        try:
            f = float(s)
            return str(int(f)) if f.is_integer() else str(f).rstrip("0").rstrip(".")
        except Exception:
            pass

    # boolean normalize
    if sl in _bool_true:
        return "true"
    if sl in _bool_false:
        return "false"

    return s


def ensure_columns(df: pd.DataFrame, cols: list[str]) -> pd.DataFrame:
    for c in cols:
        if c not in df.columns:
            df[c] = ""
    return df


def build_keys_and_rank(df: pd.DataFrame, label: str, compare_cols: list[str]) -> pd.DataFrame:
    missing = [c for c in KEY_COLS if c not in df.columns]
    if missing:
        raise SystemExit(f"Missing key column(s) in {label}: {missing}")

    # ---- KEY NORMALIZATION (fixes duplicate for 3497 vs 3497.0) ----
    df["Source_UUID__c"] = (
        df["Source_UUID__c"].astype(str).fillna("").map(strip_invisible_unicode).str.strip().str.lower()
    )

    df["RowID__c"] = df["RowID__c"].map(normalize_value)

    df["_key_norm"] = df["Source_UUID__c"] + "||" + df["RowID__c"]

    # Deterministic ordering to align DuplicateRank across files if duplicates exist
    sort_cols = ["_key_norm"] + [c for c in compare_cols if c in df.columns]
    df = df.sort_values(sort_cols, kind="mergesort").reset_index(drop=True)

    df["DuplicateRank"] = df.groupby("_key_norm").cumcount()
    return df


def safe_str(x) -> str:
    if x is None:
        return ""
    try:
        if pd.isna(x):
            return ""
    except Exception:
        pass
    return str(x)


# -------------------- Load --------------------
df1 = read_csv_safe(FILE_1)  # DSS
df2 = read_csv_safe(FILE_2)  # AutoForce

df1 = ensure_columns(df1, COMPARE_COLS)
df2 = ensure_columns(df2, COMPARE_COLS)

df1 = build_keys_and_rank(df1, "FILE_1", COMPARE_COLS)
df2 = build_keys_and_rank(df2, "FILE_2", COMPARE_COLS)

# Diagnostics
keys1 = set(df1["_key_norm"].unique())
keys2 = set(df2["_key_norm"].unique())
overlap = len(keys1 & keys2)
print(f"FILE_1 rows={len(df1)}, unique keys={len(keys1)}")
print(f"FILE_2 rows={len(df2)}, unique keys={len(keys2)}")
print(f"Key overlap (Source_UUID||RowID) = {overlap}")

# -------------------- Merge & Compare --------------------
merged = df1.merge(
    df2,
    on=["_key_norm", "DuplicateRank"],
    how="outer",
    suffixes=("_dss", "_auto"),
    indicator=True,
)

# Normalized columns for comparison (SyndicationDate__c will now compare as YYYY-MM-DD)
for col in COMPARE_COLS:
    merged[col + "__norm_dss"] = merged[col + "_dss"].map(normalize_value)
    merged[col + "__norm_auto"] = merged[col + "_auto"].map(normalize_value)

# -------------------- JSON OUTPUT --------------------
validation = []

for _, r in merged.iterrows():
    status = r["_merge"]  # both / left_only / right_only

    # Extract keys from either side (NaN-safe)
    src = r.get("Source_UUID__c_dss")
    if pd.isna(src) or src == "":
        src = r.get("Source_UUID__c_auto")

    rowid = r.get("RowID__c_dss")
    if pd.isna(rowid) or rowid == "":
        rowid = r.get("RowID__c_auto")

    src = "" if pd.isna(src) else str(src).strip()
    rowid = "" if pd.isna(rowid) else str(rowid).strip()

    attrs = {}

    if status == "both":
        # Compare values
        for col in COMPARE_COLS:
            old_n = r[col + "__norm_dss"]
            new_n = r[col + "__norm_auto"]

            # SPECIAL RULE: OLD blank AND NEW "false" => treat equal
            if old_n == "" and new_n == "false":
                continue

            if old_n != new_n:
                attrs[col] = {
                    "dss": safe_str(r[col + "_dss"]),
                    "autoForce": safe_str(r[col + "_auto"]),
                }

        entry = {
            "Source_UUID__c": src,
            "RowID__c": rowid,
            "isEqual": (len(attrs) == 0),
            "attributes": attrs,
        }
        validation.append(entry)

    elif status == "left_only":
        # Present only in FILE_1 (DSS)
        for col in COMPARE_COLS:
            v = safe_str(r.get(col + "_dss"))
            if v != "":
                attrs[col] = {"dss": v, "autoForce": ""}

        entry = {
            "Source_UUID__c": src,
            "RowID__c": rowid,
            "isEqual": False,
            "attributes": attrs,
        }
        validation.append(entry)

    else:  # right_only
        # Present only in FILE_2 (AutoForce)
        for col in COMPARE_COLS:
            v = safe_str(r.get(col + "_auto"))
            if v != "":
                attrs[col] = {"dss": "", "autoForce": v}

        entry = {
            "Source_UUID__c": src,
            "RowID__c": rowid,
            "isEqual": False,
            "attributes": attrs,
        }
        validation.append(entry)

with open(OUT_VALIDATION_JSON, "w", encoding="utf-8") as f:
    json.dump(validation, f, indent=2, ensure_ascii=False)

print("\nDONE.")
print(f"Validation JSON saved: {OUT_VALIDATION_JSON}")
print(f"Merged rows: {len(merged)}")
print("Counts by status:", merged["_merge"].value_counts().to_dict())