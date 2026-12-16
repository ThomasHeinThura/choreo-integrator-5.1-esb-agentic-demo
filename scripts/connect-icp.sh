#!/usr/bin/env bash
set -euo pipefail

# Provisions the Showcase project and 3 components in WSO2 Integration Control Plane (ICP 2.1.0),
# generates per-component runtime secrets (stored safely in .env, chmod 600),
# restarts esb-gateway, mcp-server, and ai-agent, and verifies all 3 register as RUNNING in ICP.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"
ICP_BASE_URL="${ICP_CONSOLE_URL:-https://localhost:9446}"
ICP_USER="${ICP_ADMIN_USER:-admin}"
ICP_PASS="${ICP_ADMIN_PASSWORD:-admin}"
PROJECT_HANDLE="${ICP_PROJECT:-enterprise-showcase}"
PROJECT_NAME="Enterprise Showcase"
ENV_HANDLE="${ICP_ENV:-dev}"
ROTATE_SECRET="${1:-}"

echo "Waiting for WSO2 Integration Control Plane at ${ICP_BASE_URL} ..."
for _ in $(seq 1 45); do
  if curl -sk -o /dev/null "${ICP_BASE_URL}/config.json"; then
    break
  fi
  sleep 2
done

if ! curl -sk -o /dev/null "${ICP_BASE_URL}/config.json"; then
  echo "ERROR: ICP Console did not become reachable at ${ICP_BASE_URL}" >&2
  exit 1
fi

# Apply official WSO2 OpenSearch index template idempotently when OpenSearch is running
OS_URL="${OPENSEARCH_URL:-http://localhost:9200}"
OS_TMPL="$ROOT_DIR/observability/opensearch/index-template-request.json"
if [[ -f "$OS_TMPL" ]] && curl -sf "${OS_URL}/_cluster/health" >/dev/null 2>&1; then
  if curl -sf -X PUT "${OS_URL}/_index_template/wso2_integration_application_log_template" \
      -H 'Content-Type: application/json' \
      -d @"$OS_TMPL" >/dev/null; then
    echo "Applied OpenSearch index template (wso2_integration_application_log_template)."
  fi
fi

export ICP_BASE_URL ICP_USER ICP_PASS PROJECT_HANDLE PROJECT_NAME ENV_HANDLE ENV_FILE ROTATE_SECRET

PROJECT_ID="$(python3 - <<'PY'
import json
import os
import ssl
import sys
import urllib.request

base = os.environ["ICP_BASE_URL"].rstrip("/")
user = os.environ["ICP_USER"]
password = os.environ["ICP_PASS"]
project_handle = os.environ["PROJECT_HANDLE"]
project_name = os.environ["PROJECT_NAME"]
env_handle = os.environ["ENV_HANDLE"]
env_file = os.environ["ENV_FILE"]
rotate = os.environ.get("ROTATE_SECRET") == "--rotate"

ctx = ssl._create_unverified_context()

def log(msg):
    print(msg, file=sys.stderr)

def http_json(path, payload, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(
        f"{base}{path}",
        data=json.dumps(payload).encode("utf-8"),
        headers=headers,
        method="POST",
    )
    with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
        return json.loads(resp.read().decode("utf-8"))

def gql(query, variables, token):
    res = http_json("/graphql", {"query": query, "variables": variables or {}}, token=token)
    if res.get("errors"):
        raise RuntimeError(f"GraphQL error: {res['errors']}")
    return res["data"]

# 1. Authenticate
auth = http_json("/auth/login", {"username": user, "password": password})
token = auth.get("token") or auth.get("accessToken")
if not token:
    raise RuntimeError(f"ICP login failed: {list(auth.keys())}")
log("Authenticated with WSO2 ICP 2.1.0.")

# 2. Resolve dev environment
envs = gql("{ environments { items { id name handler } } }", None, token)["environments"]["items"]
env = next((e for e in envs if e["handler"] == env_handle or e["name"] == env_handle), None)
if not env:
    raise RuntimeError(f"Environment '{env_handle}' not found in ICP: {envs}")
env_id = env["id"]
log(f"Target environment: {env['name']} ({env_id})")

# 3. Ensure project exists
projects = gql("{ projects(orgId: 1) { items { id name handler } } }", None, token)["projects"]["items"]
proj = next((p for p in projects if p["handler"] == project_handle), None)
if not proj:
    proj = gql(
        """
        mutation($project: ProjectInput!) {
          createProject(project: $project) { id name handler }
        }
        """,
        {
            "project": {
                "orgId": 1,
                "orgHandler": "default",
                "name": project_name,
                "projectHandler": project_handle,
                "handler": project_handle,
                "description": "ESB Mediation, MCP Tool Server, and Agentic AI Showcase",
            }
        },
        token,
    )["createProject"]
    log(f"Created ICP project: {proj['name']} ({proj['handler']})")
else:
    log(f"Using existing ICP project: {proj['name']} ({proj['handler']})")

project_id = proj["id"]

# 4. Ensure all 3 integration components exist
existing_comps = gql(
    """
    query($projectId: String!) {
      components(orgHandler: "default", projectId: $projectId) {
        items { id name handler componentType }
      }
    }
    """,
    {"projectId": project_id},
    token,
)["components"]["items"] or []
by_name = {c.get("handler") or c.get("name"): c for c in existing_comps}

desired = [
    ("esb-gateway", "ICP_SECRET_ESB", "ESB Mediation Gateway", "MI", "Synapse ESB 4.7.0 with 17 mediation routes and XML-to-JSON transform"),
    ("mcp-server", "ICP_SECRET_MCP", "MCP Tool Server", "BI", "Choreo Labs Integrator 5.1 MCP server exposing 8 read-only enterprise tools"),
    ("ai-agent", "ICP_SECRET_AGENT", "Agentic AI Runtime", "BI", "Choreo Labs Integrator 5.1 runtime with 4 domain agents, guardrails, and HITL"),
]

comp_ids = {}
for handle, env_key, display, rtype, desc in desired:
    if handle in by_name:
        comp = by_name[handle]
        log(f"Component already registered: {handle} ({comp['componentType']})")
    else:
        comp = gql(
            """
            mutation($component: ComponentInput!) {
              createComponent(component: $component) { id name handler componentType }
            }
            """,
            {
                "component": {
                    "projectId": project_id,
                    "orgId": 1,
                    "orgHandler": "default",
                    "name": handle,
                    "displayName": display,
                    "description": desc,
                    "componentType": rtype,
                }
            },
            token,
        )["createComponent"]
        log(f"Created ICP component: {comp['name']} ({comp['componentType']})")
    comp_ids[handle] = (comp["id"], env_key)

# 5. Load existing .env
env_lines = []
env_map = {}
if os.path.exists(env_file):
    with open(env_file, "r", encoding="utf-8") as f:
        env_lines = f.read().splitlines()
    for line in env_lines:
        if "=" in line and not line.lstrip().startswith("#"):
            k, v = line.split("=", 1)
            env_map[k.strip()] = v.strip().strip('"').strip("'")

# 6. Ensure each component has its own bound secret in ICP + .env
new_values = {}
for handle, (comp_id, env_key) in comp_ids.items():
    existing_comp_secrets = gql(
        """
        query($compId: String!, $envId: String!) {
          componentSecrets(componentId: $compId, environmentId: $envId) {
            items { keyId }
          }
        }
        """,
        {"compId": comp_id, "envId": env_id},
        token,
    )["componentSecrets"]["items"]

    if rotate or (not env_map.get(env_key)) or (len(existing_comp_secrets) == 0):
        secret = gql(
            """
            mutation($envId: String!, $compId: String!) {
              createOrgSecret(environmentId: $envId, componentId: $compId)
            }
            """,
            {"envId": env_id, "compId": comp_id},
            token,
        )["createOrgSecret"]
        new_values[env_key] = secret
        log(f"Generated bound ICP secret for {handle} -> {env_key} in .env")
    else:
        log(f"Keeping existing {env_key} in .env (pass --rotate to regenerate).")

if new_values:
    updated = []
    seen = set()
    for line in env_lines:
        stripped = line.strip()
        # Clean up legacy shared ICP_SECRET if migrating to per-component secrets
        if stripped.startswith("ICP_SECRET="):
            continue
        matched = False
        for k, v in new_values.items():
            if stripped.startswith(f"{k}="):
                updated.append(f"{k}={v}")
                seen.add(k)
                matched = True
                break
        if not matched:
            updated.append(line)
    remaining = [k for k in new_values if k not in seen]
    if remaining:
        if updated and updated[-1] != "":
            updated.append("")
        for k in remaining:
            updated.append(f"{k}={new_values[k]}")
    with open(env_file, "w", encoding="utf-8") as f:
        f.write("\n".join(updated) + "\n")
    os.chmod(env_file, 0o600)
    log("Updated .env (chmod 600).")

print(project_id)
PY
)"

echo "Applying per-component ICP secrets to esb-gateway, mcp-server, and ai-agent ..."
COMPOSE_ARGS=()
if [[ -z "${COMPOSE_FILE:-}" && ! -f "$ROOT_DIR/docker-compose.yml" && -f "$ROOT_DIR/docker-compose.ghcr.yml" ]]; then
  COMPOSE_ARGS=(-f "$ROOT_DIR/docker-compose.ghcr.yml")
fi
(cd "$ROOT_DIR" && docker compose ${COMPOSE_ARGS[@]+"${COMPOSE_ARGS[@]}"} up -d --force-recreate --no-deps esb-gateway mcp-server ai-agent)

echo "Waiting for all 3 runtimes to register heartbeats in ICP 2.1.0 ..."
export PROJECT_ID
python3 - <<'PY'
import json
import os
import ssl
import time
import urllib.request

base = os.environ["ICP_BASE_URL"].rstrip("/")
user = os.environ["ICP_USER"]
password = os.environ["ICP_PASS"]
project_id = os.environ["PROJECT_ID"]
ctx = ssl._create_unverified_context()

def http_json(path, payload, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(
        f"{base}{path}",
        data=json.dumps(payload).encode("utf-8"),
        headers=headers,
        method="POST",
    )
    with urllib.request.urlopen(req, context=ctx, timeout=15) as resp:
        return json.loads(resp.read().decode("utf-8"))

token = http_json("/auth/login", {"username": user, "password": password})["token"]
query = """
query($projectId: String!) {
  runtimes(projectId: $projectId) {
    items {
      runtimeId
      runtimeName
      runtimeType
      status
      version
      component { name displayName }
      environment { name }
      lastHeartbeat
    }
  }
}
"""

expected = {"esb-gateway", "mcp-server", "ai-agent"}
found_running = {}
for _ in range(35):
    res = http_json("/graphql", {"query": query, "variables": {"projectId": project_id}}, token=token)
    items = (res.get("data") or {}).get("runtimes", {}).get("items", [])
    found_running = {
        (it.get("component") or {}).get("name", ""): it
        for it in items
        if it.get("status") == "RUNNING"
    }
    if expected.issubset(found_running.keys()):
        break
    time.sleep(2)

print("\nWSO2 Integration Control Plane — Connected Runtimes:")
for name in ("esb-gateway", "mcp-server", "ai-agent"):
    it = found_running.get(name)
    if it:
        print(f"  [RUNNING] {name:12s} | type={it['runtimeType']} | runtime={it.get('runtimeName') or it['runtimeId']} | env={(it.get('environment') or {}).get('name')}")
    else:
        print(f"  [PENDING] {name:12s} | not yet reporting RUNNING")

if not expected.issubset(found_running.keys()):
    raise SystemExit("Timed out waiting for all 3 runtimes to register in ICP.")
PY

echo ""
echo "ICP Console ready at ${ICP_BASE_URL} (default login: admin / admin)"
