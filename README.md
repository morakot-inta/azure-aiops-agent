# Azure AIOps Agent

Ask questions about your Azure logs in plain language. An AI agent on **Microsoft Foundry** writes the KQL,
runs it through a guarded **MCP server** on Azure Functions, and answers with the evidence and the query it used.

> **Status: proof of concept.** Tested end to end in December 2026 against synthetic demo logs. Not production-ready; see [Limitations](#limitations).

![Architecture](diagrams/drawio/aiops-poc.png)

## How it works

1. A caller sends a question to the agent's OpenAI-compatible Responses endpoint with a Microsoft Entra token.
2. The agent (`gpt-4.1`) picks a tool: `list_tables` or `query_logs`.
3. The MCP server applies the limits and queries Log Analytics with its managed identity.
4. The agent answers with a summary, the key rows and the KQL.

Limits are enforced in the tool code, not left to the model:

| Guardrail | Value |
| :--- | :--- |
| Lookback window | 24 hours at most |
| Rows returned | 500 at most |
| Management commands | Rejected |
| Access to logs | Log Analytics Reader, through managed identity |

## Two runtimes, same tools

The repo builds the same agent in two ways, sharing one MCP server and one set of logs, so that only the runtime differs.

| | Prompt agent | Hosted agent |
| :--- | :--- | :--- |
| Runtime | Managed by Foundry | OpenCode in a container, run by Foundry |
| Definition | Instructions + MCP tool | Container image + Responses adapter |
| Changing instructions | Create a new agent version | Rebuild the image, then create a new version |
| Error count, same question | 28 (21 traces + 7 exceptions) | 28 (21 traces + 7 exceptions) |

In testing, the hosted agent took about 90 seconds on a cold start and 7–12 seconds per warm turn.
This was one parity check, not a benchmark.

<details>
<summary>Hosted agent architecture</summary>

![Hosted agent architecture](diagrams/drawio/aiops-hosted.png)

</details>

## Repo layout

| Path | Contents |
| :--- | :--- |
| `function/` | MCP server (TypeScript): `query_logs`, `list_tables` |
| `function-demo/` | Generates synthetic logs to query |
| `agent/` | Creates the agents and asks questions (Python) |
| `hosted/` | Container for the hosted agent |
| `terraform/` | Prompt agent stack, MCP server and demo logs |
| `terraform-hosted/` | Hosted agent stack |
| `scripts/` | Deploy, REST and smoke-test helpers |
| `diagrams/` | Editable draw.io files and PNG exports |

## Prerequisites

- An Azure subscription where you can create resources and role assignments
- A storage account with a `tfstate` container, and Storage Blob Data Contributor on it
- Quota for `gpt-4.1` in your region
- Azure CLI, Terraform 1.6+, Node.js 24, Python 3 and Azure Functions Core Tools

## Deploy the prompt agent

```bash
az login --tenant <tenant-id>

cp terraform/envs/poc.tfvars.example      terraform/envs/poc.tfvars
cp terraform/envs/poc.backend.hcl.example terraform/envs/poc.backend.hcl
# Edit both files. Change `company`, because some resource names must be globally unique.

make apply ENV=poc
make deploy-function ENV=poc   # the MCP key exists only after this step
make agent
make smoke                     # seeds logs, waits for ingestion, then tests the tools and the agent
```

Then ask a question:

```bash
.venv/bin/python agent/ask.py "Which errors happened in the last hour?"
./scripts/ask-rest.sh "Which errors happened in the last hour?"   # plain REST, no SDK
```

New logs take about 2–5 minutes to appear in Log Analytics.

## Deploy the hosted agent (optional)

Deploy the prompt agent first, because the hosted agent uses its MCP server.

```bash
cp terraform-hosted/envs/hosted.tfvars.example      terraform-hosted/envs/hosted.tfvars
cp terraform-hosted/envs/hosted.backend.hcl.example terraform-hosted/envs/hosted.backend.hcl
# Edit both files. The poc_* values must match the first stack.

make apply ENV=hosted
./scripts/build-hosted-image.sh v1
POC_RG=<poc-resource-group> POC_APP=<poc-function-app> .venv/bin/python agent/create_hosted_agent.py v1
./scripts/ask-hosted-rest.sh "How many errors were there in the last 24 hours?"
```

## Clean up

```bash
make destroy ENV=hosted
make destroy ENV=poc
```

If destroy reports that the resource group still contains resources, delete the
"Failure Anomalies" alert rules that Application Insights created, then run it again.

## Limitations

- **MCP authentication uses a function key.** The next step is Microsoft Entra authentication with the agent's identity.
- **The hosted agent can run shell commands**, and its environment holds the MCP key and a short-lived model token.
  Log text is untrusted input, and the instruction to treat it as data is not a security boundary. Restrict the
  `bash`, `edit` and `webfetch` permissions in `hosted/opencode.json` before using real logs.
- **Log content goes to the model.** Check for personal or sensitive data before connecting a real workspace.
- **One workspace, no per-user access control.** Every caller sees what the function's identity can read.
- **The instructions describe the demo schema.** Update `agent/instructions.md` and `hosted/AGENTS.md` for other workspaces.

## License

[MIT](LICENSE)
