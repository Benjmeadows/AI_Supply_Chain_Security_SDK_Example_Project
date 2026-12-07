import json
import os
import sys

from dotenv import load_dotenv
from model_security_client.api import ModelSecurityAPIClient

# Loads .env from the current directory (or the nearest parent).
# override=True: values in .env always take precedence over existing shell env vars.
load_dotenv(override=True)


def require(name):
    value = os.getenv(name)
    if not value:
        sys.exit(f"Error: {name} is not set (add it to your .env file)")
    return value


BASE_URL = os.getenv(
    "MODEL_SECURITY_API_ENDPOINT", "https://api.sase.paloaltonetworks.com/aims"
)
SECURITY_GROUP_UUID = require("MODEL_SECURITY_GROUP_UUID")
MODEL_URI = require("MODEL_URI")
LABELS = json.loads(os.getenv("SCAN_LABELS", '{"Trust": "Allow"}'))

# MODEL_SECURITY_CLIENT_ID, MODEL_SECURITY_CLIENT_SECRET and TSG_ID are read
# from the environment by the client itself, so .env covers them too.
client = ModelSecurityAPIClient(base_url=BASE_URL)

result = client.scan(
    security_group_uuid=SECURITY_GROUP_UUID,
    model_uri=MODEL_URI,
    labels=LABELS,
)
print(f"Scan completed: {result}")
