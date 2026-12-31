#!/usr/bin/env python3
"""Create (or version up) log-agent-hosted: the container-based comparison agent.

Infra comes from terraform-hosted outputs; the image must already be pushed
(scripts/build-hosted-image.sh). Steps, per the hosted-agent quickstart + permissions reference:
  1. create_version with HostedAgentDefinition (container image, cpu/memory, env, responses protocol)
  2. poll the version until provisioning status = active
  3. grant the platform-created AGENT identity Cognitive Services OpenAI User on the account
     (its principal id only exists after creation, so Terraform cannot do this)
  4. grant the deployer Foundry Agent Consumer at project scope (caller role for the endpoint)
  5. route the agent endpoint 100% to the new version (responses protocol)
  6. best-effort App Insights project connection for Foundry portal cloud traces

Usage: python3 agent/create_hosted_agent.py [image-tag]   (default v1)
"""

import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient
from azure.ai.projects.models import (
    AgentEndpointConfig,
    ContainerConfiguration,
    FixedRatioVersionSelectionRule,
    HostedAgentDefinition,
    ProtocolConfiguration,
    ProtocolVersionRecord,
    ResponsesProtocolConfiguration,
    VersionSelector,
)

ROOT = Path(__file__).resolve().parent.parent
AGENT_NAME = "log-agent-hosted"
# shared tool endpoint lives in the PoC stack (override with env POC_RG / POC_APP)
POC_RG = os.environ.get("POC_RG", "rg-acme-aiops-poc-sea")
POC_APP = os.environ.get("POC_APP", "func-acme-aiops-poc-sea")
APPI_CONNECTION_NAME = "appinsights-tracing"


def tf_output(name: str) -> str:
    return subprocess.run(
        ["terraform", "-chdir=terraform-hosted", "output", "-raw", name],
        cwd=ROOT, capture_output=True, text=True, check=True,
    ).stdout.strip()


def az(*args: str) -> str:
    return subprocess.run(["az", *args], capture_output=True, text=True, check=True).stdout.strip()


def mcp_function_key() -> str:
    key = json.loads(az("functionapp", "keys", "list", "-g", POC_RG, "-n", POC_APP,
                        "--query", "systemKeys.mcp_extension", "-o", "json"))
    if not key:
        sys.exit("mcp_extension key is null — deploy the PoC function code first: make deploy-function ENV=poc")
    return key


def ensure_role(role: str, scope: str, principal_id: str, principal_type: str = "ServicePrincipal") -> None:
    existing = json.loads(az("role", "assignment", "list", "--assignee-object-id", principal_id,
                             "--scope", scope, "--query", "[?roleDefinitionName=='%s']" % role, "-o", "json"))
    if existing:
        print(f"role already assigned: {role} -> {principal_id[:8]}…")
        return
    az("role", "assignment", "create", "--role", role, "--scope", scope,
       "--assignee-object-id", principal_id, "--assignee-principal-type", principal_type,
       "--only-show-errors", "-o", "none")
    print(f"role assigned: {role} -> {principal_id[:8]}…")


def ensure_appinsights_connection(credential, account_id: str, project_name: str, appi_id: str, cs: str) -> None:
    """Best-effort: Foundry portal cloud traces need an App Insights project connection.
    Telemetry itself flows via APPLICATIONINSIGHTS_CONNECTION_STRING in the container env either way."""
    url = (f"https://management.azure.com{account_id}/projects/{project_name}"
           f"/connections/{APPI_CONNECTION_NAME}?api-version=2025-06-01")
    token = credential.get_token("https://management.azure.com/.default").token
    for auth_type, credentials in (
        ("ConnectionString", {"connectionString": cs}),
        ("ApiKey", {"key": cs}),
    ):
        body = json.dumps({"properties": {
            "category": "AppInsights", "authType": auth_type,
            "target": appi_id, "credentials": credentials,
            "metadata": {"ResourceId": appi_id},
        }}).encode()
        req = urllib.request.Request(url, data=body, method="PUT",
                                     headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req) as resp:
                resp.read()
            print(f"app insights connection created (authType={auth_type})")
            return
        except urllib.error.HTTPError as e:
            print(f"app insights connection authType={auth_type} rejected: {e.code} {e.read()[:200]!r}")
    print("WARNING: no App Insights project connection — portal traces unavailable; AppI blade still gets telemetry")


def main() -> None:
    tag = sys.argv[1] if len(sys.argv) > 1 else "v1"
    endpoint = tf_output("foundry_project_endpoint")
    account_id = tf_output("foundry_account_id")
    project_id = tf_output("foundry_project_id")
    project_name = project_id.rstrip("/").split("/")[-1]
    image = f"{tf_output('container_registry_login_server')}/{tf_output('agent_image_repository')}:{tag}"
    model = tf_output("model_deployment_name")
    appi_cs = tf_output("app_insights_connection_string")
    sub = account_id.split("/")[2]
    rg = account_id.split("/")[4]
    appi_id = (f"/subscriptions/{sub}/resourceGroups/{rg}"
               f"/providers/microsoft.insights/components/{rg.replace('rg-', 'appi-', 1)}")

    env = {
        "AZURE_OPENAI_BASE_URL": tf_output("model_openai_base_url"),
        "OPENCODE_MODEL": f"foundry/{model}",
        "MCP_URL": tf_output("mcp_server_url"),
        "MCP_KEY": mcp_function_key(),
        "PYTHONNOUSERSITE": "1",
    }
    # NOTE: APPLICATIONINSIGHTS_CONNECTION_STRING and all FOUNDRY_*/AGENT_* names are RESERVED:
    # the platform injects them itself (App Insights value comes from the project connection).

    with DefaultAzureCredential() as credential, AIProjectClient(
        endpoint=endpoint, credential=credential
    ) as project:
        ensure_appinsights_connection(credential, account_id, project_name, appi_id, appi_cs)

        created = None
        for memory in ("2Gi",):  # valid tiers: (0.25,0.5Gi) (0.5,1Gi) (1,2Gi) (2,4Gi) (4,8Gi) (8,16Gi) (16,32Gi)
            try:
                created = project.agents.create_version(
                    agent_name=AGENT_NAME,
                    description="Comparison solution: OpenCode harness in a container, same MCP tools + logs as the prompt-agent PoC",
                    definition=HostedAgentDefinition(
                        cpu="1",
                        memory=memory,
                        container_configuration=ContainerConfiguration(image=image),
                        environment_variables=env,
                        protocol_versions=[ProtocolVersionRecord(protocol="responses", version="2.0.0")],
                    ),
                )
                break
            except Exception as e:  # noqa: BLE001 - surface the service validation message, try next memory spec
                print(f"create_version with memory={memory} failed: {e}")
        if created is None:
            sys.exit("could not create the hosted agent version")
        print(f"version created: {created.version} (image {image})")

        for attempt in range(60):
            details = project.agents.get_version(agent_name=AGENT_NAME, agent_version=created.version)
            status = details.status
            print(f"provisioning: {status} (attempt {attempt + 1}/60)")
            if status == "active":
                break
            if status == "failed":
                sys.exit(f"hosted agent provisioning failed: {details}")
            time.sleep(10)
        else:
            sys.exit("timed out waiting for the hosted agent version to become active")

        identity = details.instance_identity
        for _ in range(30):
            if identity and identity.principal_id:
                break
            time.sleep(5)
            details = project.agents.get_version(agent_name=AGENT_NAME, agent_version=created.version)
            identity = details.instance_identity
        if not identity or not identity.principal_id:
            sys.exit("agent identity principal id never appeared")
        ensure_role("Cognitive Services OpenAI User", account_id, identity.principal_id)

        deployer = az("ad", "signed-in-user", "show", "--query", "id", "-o", "tsv")
        ensure_role("Foundry Agent Consumer", project_id, deployer, "User")

        project.agents.update_details(
            agent_name=AGENT_NAME,
            agent_endpoint=AgentEndpointConfig(
                version_selector=VersionSelector(version_selection_rules=[
                    FixedRatioVersionSelectionRule(agent_version=created.version, traffic_percentage=100),
                ]),
                protocol_configuration=ProtocolConfiguration(responses=ResponsesProtocolConfiguration()),
            ),
        )
        print(f"endpoint routed 100% to version {created.version}")
        print(f"endpoint: {endpoint}/agents/{AGENT_NAME}/endpoint/protocols/openai/responses?api-version=v1")
        print("next: ./scripts/ask-hosted-rest.sh \"Which errors happened last night?\"")


if __name__ == "__main__":
    main()
