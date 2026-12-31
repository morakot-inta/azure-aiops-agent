import { app, InvocationContext, arg } from "@azure/functions";
import { DefaultAzureCredential } from "@azure/identity";
import { LogsQueryClient, LogsQueryResultStatus } from "@azure/monitor-query";

// Guardrails are enforced here, in code — never left to the LLM's judgement.
const MAX_HOURS = 24;
const MAX_ROWS = 500;

const credential = new DefaultAzureCredential();
const client = new LogsQueryClient(credential);

interface QueryArgs {
  kql?: string;
  hours?: number;
  limit?: number;
}

export async function queryLogs(_toolArguments: unknown, context: InvocationContext): Promise<string> {
  const args = context.triggerMetadata?.mcptoolargs as QueryArgs | undefined;
  const workspaceId = process.env.LOG_WORKSPACE_ID;
  if (!workspaceId) {
    return JSON.stringify({ error: "LOG_WORKSPACE_ID is not configured on the function app" });
  }

  const kql = (args?.kql ?? "").trim();
  if (!kql) {
    return JSON.stringify({ error: "kql is required" });
  }
  if (kql.startsWith(".")) {
    return JSON.stringify({ error: "management commands are not allowed; send a read-only KQL query" });
  }

  const hours = Math.min(Math.max(Math.floor(args?.hours ?? 1), 1), MAX_HOURS);
  const limit = Math.min(Math.max(Math.floor(args?.limit ?? 100), 1), MAX_ROWS);
  const query = `${kql}\n| take ${limit}`;

  context.log(`query_logs: hours=${hours} limit=${limit} kql=${kql}`);

  try {
    const result = await client.queryWorkspace(workspaceId, query, { duration: `PT${hours}H` });
    if (result.status === LogsQueryResultStatus.PartialFailure) {
      return JSON.stringify({ error: result.partialError.message, query, partial: true });
    }
    const table = result.tables[0];
    const columns = table?.columnDescriptors?.map((c) => c.name) ?? [];
    const rows = (table?.rows ?? []).map((r) => Object.fromEntries(columns.map((c, i) => [c, r[i]])));
    return JSON.stringify({ query, timespanHours: hours, rowCount: rows.length, columns, rows });
  } catch (e) {
    return JSON.stringify({ error: String(e), query });
  }
}

app.mcpTool("query_logs", {
  toolName: "query_logs",
  description:
    "Run a read-only KQL query against the Azure Monitor Log Analytics workspace and return rows as JSON. " +
    "Always scoped to a lookback window (hours, max 24) and a row limit (max 500). " +
    "Use list_tables first if unsure which tables exist. Example kql: " +
    "AppTraces | where SeverityLevel >= 3 | project TimeGenerated, AppRoleName, Message | order by TimeGenerated desc",
  toolProperties: {
    kql: arg.string().describe("Read-only KQL query text (no management commands starting with '.')."),
    hours: arg.number().describe("Lookback window in hours, 1-24. Default 1.").optional(),
    limit: arg.number().describe("Maximum rows to return, 1-500. Default 100.").optional(),
  },
  handler: queryLogs,
});
