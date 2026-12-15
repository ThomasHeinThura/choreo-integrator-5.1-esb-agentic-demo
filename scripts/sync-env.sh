#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$DIR/.env"
CFG_PATH="${OPENCODE_CONFIG:-$HOME/.config/opencode/opencode.json}"

if [[ ! -f "$CFG_PATH" ]]; then
  echo "[WARN] OpenCode config not found at $CFG_PATH. Copy .env.example to .env and fill MODEL_API_KEY."
  exit 1
fi

python3 - "$CFG_PATH" "$ENV_FILE" <<'PY'
import json, os, sys

cfg_path, env_path = sys.argv[1], sys.argv[2]
with open(cfg_path, encoding="utf-8") as f:
    data = json.load(f)

providers = data.get("providers", {})
if "azure-foundry" not in providers:
    raise SystemExit("Provider 'azure-foundry' not found in OpenCode config")

settings = providers["azure-foundry"].get("settings", {})
base_url = settings.get("baseURL", "").strip()
api_key = settings.get("apiKey", "").strip()
if not base_url or not api_key:
    raise SystemExit("azure-foundry baseURL or apiKey missing in OpenCode config")

lines = [
    f"MODEL_SERVICE_URL={base_url}",
    f"MODEL_API_KEY={api_key}",
    "MODEL_DEPLOYMENT_ID=gpt-6-luna",
    "POSTGRES_PASSWORD=choreo_demo_pass",
]
with open(env_path, "w", encoding="utf-8") as out:
    out.write("\n".join(lines) + "\n")
os.chmod(env_path, 0o600)
print(f"[OK] Synced {env_path} from OpenCode azure-foundry (gpt-6-luna)")
PY
