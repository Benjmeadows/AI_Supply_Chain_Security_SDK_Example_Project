# AI_Supply_Chain_Security_SDK_Example_Project
This project has a simple setup that teaches customers how to use the SDK for PRISMA AIRS' AI Supply Chain Security product

## Prerequisites

- macOS or Linux with `bash`
- **Python 3.11** (required to install the SDK), available as `python3.11`, through `pyenv`, or through `uv`
  - e.g. `brew install python@3.11`, `pyenv install 3.11`, or `uv python install 3.11`
- `curl` and `jq` (e.g. `brew install jq`)
- Access to **Strata Cloud Manager** to get your client ID, client secret, TSG ID and Supply Chain workspace name

## Setup

### 1. Create your `.env` file

Copy the example file:

```bash
cp .env.example .env
```

Open `.env` and fill in these **required** values. Get all four from **Strata Cloud Manager**:

| Variable | Description |
| --- | --- |
| `MODEL_SECURITY_CLIENT_ID` | Your service account client ID |
| `MODEL_SECURITY_CLIENT_SECRET` | Your service account client secret |
| `TSG_ID` | Your Tenant Service Group ID |
| `SUPPLY_CHAIN_WORKSPACE_NAME` | Your AI Supply Chain Security workspace name (the SDK reads it directly from the environment) |

To run a scan with `example_sdk_runner.py`, you also need:

| Variable | Description |
| --- | --- |
| `MODEL_SECURITY_GROUP_UUID` | UUID of the security group to scan against |
| `MODEL_URI` | URI of the model to scan |

These are optional:

| Variable | Default |
| --- | --- |
| `MODEL_SECURITY_API_ENDPOINT` | `https://api.sase.paloaltonetworks.com/aims` |
| `MODEL_SECURITY_TOKEN_ENDPOINT` | `https://auth.apps.paloaltonetworks.com/oauth2/access_token` |
| `SCAN_LABELS` | `{"Trust": "Allow"}` (JSON) |

Values in `.env` always take precedence over variables already set in your shell. `.env` is listed in `.gitignore`, so never commit it.

### 2. Run the setup script

```bash
./setup.sh
```

`setup.sh` does the following:

1. Loads the variables from `.env` and checks that the required ones are set.
2. Creates a Python 3.11 virtual environment in `.venv`.
3. Runs `install.sh`, which authenticates with your credentials and returns the private PyPI URL for the SDK. You don't need to run `install.sh` yourself.
4. Installs the SDK with:
   ```bash
   pip install "model-security-client[all]" --extra-index-url <URL from install.sh>
   ```

If any step fails, the script stops and prints the error.

Optional overrides:

```bash
./setup.sh path/to/other.env               # use a different env file
PYTHON=/path/to/python3.11 ./setup.sh      # use a specific Python 3.11 interpreter
```

### 3. Run the example

```bash
source .venv/bin/activate
python example_sdk_runner.py
```

The runner reads its settings from `.env`, scans the model at `MODEL_URI`, and prints the result.

## Troubleshooting

| Error | Fix |
| --- | --- |
| `.env file not found` | Run `cp .env.example .env` and fill it in. |
| `Required variable(s) missing or empty` | Set the listed variables in `.env`. |
| `Python 3.11 not found` | Install Python 3.11 (see Prerequisites), or set `PYTHON=/path/to/python3.11`. |
| `Existing virtualenv ... uses Python X` | Run `rm -rf .venv` and run `./setup.sh` again. |
| `Failed to obtain SCM access token` | Check `MODEL_SECURITY_CLIENT_ID`, `MODEL_SECURITY_CLIENT_SECRET` and `TSG_ID`. |
| `MODEL_SECURITY_GROUP_UUID is not set` / `MODEL_URI is not set` | Add these to `.env` before running the example. |
