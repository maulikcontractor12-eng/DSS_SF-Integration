
import boto3
import os
import sys

# -------- CONFIG --------
LOCAL_FILE = r"C:\Scripts\syndication_export.csv"
BUCKET_NAME = "autoforce-dss-ppg-consistency"
S3_KEY = "syndication_extract.csv"
AWS_PROFILE = "prod-ci-intermediate-invoicing"
AWS_REGION = "eu-central-1"
# ------------------------

def upload_file():
    # Validate local file
    if not os.path.exists(LOCAL_FILE):
        print(f"ERROR: File not found: {LOCAL_FILE}")
        sys.exit(1)

    # Create session using AWS profile
    session = boto3.Session(
        profile_name="prod-ci-intermediate-invoicing",
    	region_name="eu-central-1"
    )

    s3 = session.client("s3")

    try:
        print(f"Uploading {LOCAL_FILE} to s3://{BUCKET_NAME}/{S3_KEY}")
        s3.upload_file(
            Filename=LOCAL_FILE,
            Bucket=BUCKET_NAME,
            Key=S3_KEY
        )
        print("Upload completed successfully")

    except Exception as e:
        print("Upload failed")
        print(str(e))
        sys.exit(1)


if __name__ == "__main__":
    upload_file()
