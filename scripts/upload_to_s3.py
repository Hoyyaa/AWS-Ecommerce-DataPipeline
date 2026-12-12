import logging
import boto3
from botocore.exceptions import NoCredentialsError, ClientError
import os

logging.basicConfig(level=logging.INFO)
s3_client = boto3.client("s3")

class S3Upload(object):
    def __init__(self, bucket_name):
        self.bucket_name = bucket_name

    def upload_file(self, file_path, s3_key):
        try:
            s3_client.upload_file(file_path, self.bucket_name, s3_key)
            logging.info(f"File {file_path} uploaded to {self.bucket_name}/{s3_key}")
        except FileNotFoundError:
            logging.error(f"The file {file_path} was not found.")
        except NoCredentialsError:
            logging.error("Credentials not available.")
        except ClientError as e:
            logging.error(f"Client error: {e}")

    def upload_directory(self, directory_path, s3_prefix=""):
        for root, dirs, files in os.walk(directory_path):
            for file in files:
                file_path = os.path.join(root, file)
                relative_path = os.path.relpath(file_path, directory_path)
                s3_key = os.path.join(s3_prefix, relative_path).replace("\\", "/")
                self.upload_file(file_path, s3_key)