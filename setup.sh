#!/bin/bash
#
# Project setup wrapper.
#
#   1. Loads environment variables from .env (without executing it as shell code)
#   2. Validates the variables install.sh requires
#   3. Creates a Python 3.11 virtual environment in .venv
#   4. Runs install.sh to obtain the private PyPI URL
#   5. pip installs "model-security-client[all]" using that URL as an extra index
#
# Usage: ./setup.sh [path/to/.env]
#
# Optional overrides (set in your shell before running):
#   PYTHON=/path/to/python3.11   Python 3.11 interpreter to use
#   VENV_DIR=.venv               Where to create the virtual environment

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="${1:-$SCRIPT_DIR/.env}"
INSTALL_SCRIPT="$SCRIPT_DIR/install.sh"
VENV_DIR="${VENV_DIR:-$SCRIPT_DIR/.venv}"
REQUIRED_PYTHON="3.11"
REQUIRED_VARS="MODEL_SECURITY_CLIENT_ID MODEL_SECURITY_CLIENT_SECRET TSG_ID"

info()  { echo "==> $*"; }
error() { echo "Error: $*" >&2; }
die()   { error "$*"; exit 1; }

# ---------------------------------------------------------------------------
# 1. Load .env
# ---------------------------------------------------------------------------
# Parsed line by line rather than `source`d, so values containing $, `, spaces
# etc. (common in client secrets) are taken literally and never executed.
load_env_file() {
    local file="$1" line key value lineno=0

    [[ -f "$file" ]] || die ".env file not found at '$file'. Copy .env.example to .env and fill it in."
    [[ -r "$file" ]] || die ".env file '$file' is not readable."

    while IFS= read -r line || [[ -n "$line" ]]; do
        lineno=$((lineno + 1))
        line="${line%$'\r'}"                                  # tolerate CRLF files
        [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue       # skip blanks/comments
        line="$(echo "$line" | sed -E 's/^[[:space:]]*(export[[:space:]]+)?//')"

        if [[ ! "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=(.*)$ ]]; then
            die "Malformed line $lineno in $file (expected KEY=VALUE)."
        fi
        key="${BASH_REMATCH[1]}"
        value="${BASH_REMATCH[2]}"

        # Trim surrounding whitespace
        value="${value#"${value%%[![:space:]]*}"}"
        value="${value%"${value##*[![:space:]]}"}"

        # Strip matching surrounding quotes; otherwise drop an inline " # comment"
        if [[ "$value" =~ ^\"(.*)\"$ || "$value" =~ ^\'(.*)\'$ ]]; then
            value="${BASH_REMATCH[1]}"
        else
            value="$(echo "$value" | sed -E 's/[[:space:]]+#.*$//')"
        fi

        export "$key=$value"
    done < "$file"
}

info "Loading environment from $ENV_FILE"
load_env_file "$ENV_FILE"

# ---------------------------------------------------------------------------
# 2. Validate prerequisites
# ---------------------------------------------------------------------------
missing=""
for var in $REQUIRED_VARS; do
    [[ -n "${!var:-}" ]] || missing="$missing $var"
done
[[ -z "$missing" ]] || die "Required variable(s) missing or empty in $ENV_FILE:$missing"

for cmd in curl jq; do
    command -v "$cmd" >/dev/null 2>&1 || die "'$cmd' is required by install.sh but was not found on PATH (try: brew install $cmd)."
done

[[ -f "$INSTALL_SCRIPT" ]] || die "install.sh not found at '$INSTALL_SCRIPT'."

# ---------------------------------------------------------------------------
# 3. Python 3.11 virtual environment
# ---------------------------------------------------------------------------
python_version() { "$1" -c 'import sys; print("%d.%d" % sys.version_info[:2])' 2>/dev/null; }

find_python() {
    local candidate
    if [[ -n "${PYTHON:-}" ]]; then
        echo "$PYTHON"; return
    fi
    if command -v "python$REQUIRED_PYTHON" >/dev/null 2>&1; then
        command -v "python$REQUIRED_PYTHON"; return
    fi
    if command -v pyenv >/dev/null 2>&1; then
        candidate="$(pyenv prefix "$REQUIRED_PYTHON" 2>/dev/null | head -n1)/bin/python"
        [[ -x "$candidate" ]] && { echo "$candidate"; return; }
    fi
    if command -v uv >/dev/null 2>&1; then
        candidate="$(uv python find "$REQUIRED_PYTHON" 2>/dev/null || true)"
        [[ -n "$candidate" ]] && { echo "$candidate"; return; }
    fi
    return 1
}

if [[ -x "$VENV_DIR/bin/python" ]]; then
    venv_ver="$(python_version "$VENV_DIR/bin/python")"
    [[ "$venv_ver" == "$REQUIRED_PYTHON" ]] \
        || die "Existing virtualenv at $VENV_DIR uses Python ${venv_ver:-unknown}, not $REQUIRED_PYTHON. Remove it (rm -rf \"$VENV_DIR\") and re-run."
    info "Reusing existing Python $REQUIRED_PYTHON virtualenv at $VENV_DIR"
else
    PY="$(find_python)" || die "Python $REQUIRED_PYTHON not found. Install it (e.g. 'brew install python@3.11', 'pyenv install 3.11', or 'uv python install 3.11') or set PYTHON=/path/to/python3.11."
    py_ver="$(python_version "$PY")"
    [[ "$py_ver" == "$REQUIRED_PYTHON" ]] || die "$PY is Python ${py_ver:-unknown}, but $REQUIRED_PYTHON is required."
    info "Creating Python $REQUIRED_PYTHON virtualenv at $VENV_DIR (using $PY)"
    "$PY" -m venv "$VENV_DIR" || die "Failed to create virtualenv at $VENV_DIR."
fi

VENV_PY="$VENV_DIR/bin/python"
"$VENV_PY" -m pip install --quiet --upgrade pip || die "Failed to upgrade pip in $VENV_DIR."

# ---------------------------------------------------------------------------
# 4. Run install.sh to get the private PyPI URL
# ---------------------------------------------------------------------------
# install.sh's stderr flows straight to the terminal; only stdout (the URL) is captured.
info "Running install.sh to obtain the Model Security PyPI URL"
set +e
PYPI_URL="$(bash "$INSTALL_SCRIPT")"
status=$?
set -e
[[ $status -eq 0 ]] || die "install.sh failed (exit code $status). See the message above."

PYPI_URL="$(echo "$PYPI_URL" | tail -n1 | tr -d '[:space:]')"
[[ "$PYPI_URL" =~ ^https?:// ]] || die "install.sh did not return a valid URL."
# The URL embeds credentials, so it is intentionally not printed.
info "Obtained PyPI URL"

# ---------------------------------------------------------------------------
# 5. Install the SDK
# ---------------------------------------------------------------------------
info "Installing model-security-client[all] and python-dotenv"
"$VENV_PY" -m pip install "model-security-client[all]" python-dotenv --extra-index-url "$PYPI_URL" \
    || die "pip install failed (see output above)."

info "Done. Activate the environment with:  source \"$VENV_DIR/bin/activate\""
info "Then run:  python example_sdk_runner.py"
