#!/usr/bin/env python3
"""Create (or version up) the log-agent prompt agent in the Foundry project.

Reads everything from terraform outputs; fetches the MCP webhook system key via az CLI.
Prereqs: az login --tenant <tenant-id>, terraform apply done, function code deployed
(the mcp_extension key only exists after the first MCP deployment).

Usage: python3 agent/create_agent.py
"""

import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient
from azure.ai.projects.models import MCPTool, PromptAgentDefinition

ROOT = Path(__file__).resolve().parent.parent
AGENT_NAME = "log-agent"
CONNECTION_NAME = "azure-logs-mcp"


def tf_output(name: str) -> str:
    return subprocess.run(
        ["terraform", "-chdir=terraform", "output", "-raw", name],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.strip()


def mcp_function_key(app_name: str, rg: str) -> str:
    out = subprocess.run(
        ["az", "functionapp", "keys", "list", "-g", rg, "-n", app_name,
         "--query", "systemKeys.mcp_extension", "-o", "json"],
        capture_output=True, text=True, check=True,
    ).stdout.strip()
    key = json.loads(out)
    if not key:
        sys.exit("mcp_extension key is null — deploy the function code first: make deploy-function")
    return key


def ensure_mcp_connection(credential, endpoint: str, mcp_url: str, key: str) -> str:
    """Store the MCP function key in a project connection (ARM, CustomKeys).

    The Agent Service rejects secrets in MCPTool.headers ("use project_connection_id instead"),
    so the key lives in a CustomKeys connection: each entry in credentials.keys is sent as an
    HTTP header, here x-functions-key, on every MCP call.
    """
    ws_id = tf_output("log_workspace_resource_id")
    m = re.match(r"/subscriptions/([^/]+)/resourceGroups/([^/]+)/", ws_id)
    sub, rg = m.group(1), m.group(2)
    account = endpoint.split("//")[1].split(".")[0]
    project = endpoint.rstrip("/").split("/")[-1]
    url = (
        f"https://management.azure.com/subscriptions/{sub}/resourceGroups/{rg}"
        f"/providers/Microsoft.CognitiveServices/accounts/{account}/projects/{project}"
        f"/connections/{CONNECTION_NAME}?api-version=2025-06-01"
    )
    token = credential.get_token("https://management.azure.com/.default").token
    body = json.dumps({
        "properties": {
            "category": "CustomKeys",
            "authType": "CustomKeys",
            "target": mcp_url,
            "credentials": {"keys": {"x-functions-key": key}},
        }
    }).encode()
    req = urllib.request.Request(
        url, data=body, method="PUT",
        headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req) as resp:
        conn = json.loads(resp.read())
    return conn.get("id") or CONNECTION_NAME


def main() -> None:
    endpoint = tf_output("foundry_project_endpoint")
    model = tf_output("model_deployment_name")
    mcp_url = tf_output("mcp_server_url")
    app_name = tf_output("function_app_name")
    rg = tf_output("resource_group_name")
    instructions = (ROOT / "agent" / "instructions.md").read_text(encoding="utf-8")

    key = mcp_function_key(app_name, rg)

    with DefaultAzureCredential() as credential, AIProjectClient(
        endpoint=endpoint, credential=credential
    ) as project:
        connection_id = ensure_mcp_connection(credential, endpoint, mcp_url, key)
        mcp_tool = MCPTool(
            server_label="azure-logs",
            server_url=mcp_url,
            project_connection_id=connection_id,
            allowed_tools=["query_logs", "list_tables"],
            require_approval="never",  # PoC: read-only tools, guardrails enforced in the tool code
        )
        agent = project.agents.create_version(
            agent_name=AGENT_NAME,
            definition=PromptAgentDefinition(
                model=model,
                instructions=instructions,
                tools=[mcp_tool],
            ),
        )
        print(f"agent created: name={agent.name} version={agent.version}")
        print(f"endpoint: {endpoint}/agents/{AGENT_NAME}/endpoint/protocols/openai/responses?api-version=v1")
        print("next: python3 agent/ask.py \"Which errors happened last night?\"")


if __name__ == "__main__":
    main()
